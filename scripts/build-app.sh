#!/bin/bash
# Assemble KiwiDesk.app from the release build (#89).
#
# SwiftPM cannot emit an .app, so the bundle is assembled here.
# Everything the plist declares is derived, never re-typed: the
# version comes from KiwiDeskVersion.swift (the same constant
# `kiwidesk --version` prints) and the two icon keys come from
# actool's own partial plist. A second hand-maintained copy of
# either would be one more thing to forget on release day.
#
# Usage:
#   scripts/build-app.sh [--identity <id>] [--notarize <profile>]
#                        [--output <dir>] [--skip-build] [--dmg]
#                        [--zip]
#
#   --identity   Signing identity. Omit it and the sole
#                "Developer ID Application" identity in the
#                keychain is used, falling back to "-" (ad-hoc)
#                when there is none — so this needs no argument
#                on a release machine nor on a contributor's.
#                Ad-hoc works with no Apple account, but its code
#                identity IS the binary hash, so macOS treats
#                every rebuild as a different app and the
#                Accessibility grant resets each time. Any stable
#                certificate (a self-signed one is enough) keeps
#                the grant across rebuilds; a Developer ID
#                identity is the one that can also be notarized
#                for distribution.
#   --notarize   Submit to Apple and staple, using a notarytool
#                keychain profile you created yourself with
#                `xcrun notarytool store-credentials`. Requires a
#                Developer ID identity. This script never handles
#                your credentials — it only names the profile.
#   --dmg        Also wrap the finished bundle in a disk image for
#                the website download. The Homebrew cask installs
#                from a .zip and never needs this. Combine with
#                --notarize: the disk image is a separate piece of
#                signed code and needs its own ticket (see step 7).
#   --zip        Also archive the finished bundle for the Homebrew
#                cask and the release upload (#32, #105). Built
#                after step 6 so the app inside is already
#                stapled — see step 8 for why the archive itself
#                neither can nor should carry a ticket.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IDENTITY=""
NOTARY_PROFILE=""
OUT="$ROOT/.build/app"
SKIP_BUILD=0
ALLOW_NO_ICON=0
MAKE_DMG=0
MAKE_ZIP=0

usage() {
    cat <<'EOF'
Assemble KiwiDesk.app from the release build (#89).

Usage: scripts/build-app.sh [options]

  --identity <id>    Signing identity. Omit to use the sole
                     "Developer ID Application" in the keychain,
                     falling back to "-" (ad-hoc) when none.
  --notarize <prof>  Submit to Apple and staple, via a notarytool
                     keychain profile (needs a Developer ID).
  --output <dir>     Where to write the bundle (default .build/app).
  --skip-build       Reuse the existing release build.
  --dmg              Also wrap the bundle in a disk image.
  --zip              Also archive the bundle (cask / release).
  --allow-no-icon    Proceed even if actool cannot compile the icon.
  -h, --help         Show this help and exit.
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --identity|--notarize|--output)
            # Named, because `set -u` alone would report only a
            # bare "$2: unbound variable".
            [ "$#" -ge 2 ] || {
                echo "error: $1 needs a value" >&2
                exit 2
            }
            case "$1" in
                --identity) IDENTITY="$2" ;;
                --notarize) NOTARY_PROFILE="$2" ;;
                --output)   OUT="$2" ;;
            esac
            shift 2 ;;
        --skip-build) SKIP_BUILD=1; shift ;;
        --dmg) MAKE_DMG=1; shift ;;
        --zip) MAKE_ZIP=1; shift ;;
        --allow-no-icon) ALLOW_NO_ICON=1; shift ;;
        *) echo "error: unknown argument '$1'" >&2; exit 2 ;;
    esac
done

# Temporary artifacts are cleared on ANY exit, not just a clean
# one. A rejected submission or a dropped connection mid-staple
# used to strand a full zipped copy of the bundle and the disk
# image staging tree in the output directory. Declared here so
# the handler can never trip `set -u` on a path the run had not
# reached yet.
STAGE=""
DMG_PARTIAL=""
APP_ZIP=""
DMG_UNTICKETED=0
cleanup_temp() {
    # `set +e` first, and it is load-bearing: errexit applies
    # inside a trap handler too, so a single failing `rm` would
    # abort the handler BEFORE the later lines — stranding the
    # partial image this exists to remove — and would replace
    # the script's real exit status with 1. `rm -f` returns 0
    # for a missing file, so this only bites when the output
    # directory itself refuses the unlink (`--output` is
    # user-supplied and unvalidated), which is precisely the
    # case no ordinary run exercises.
    set +e
    # A second signal would end the handler between two lines.
    trap '' HUP INT TERM
    [ -n "$APP_ZIP" ] && rm -f "$APP_ZIP"
    [ -n "$STAGE" ] && rm -rf "$STAGE"
    [ -n "$DMG_PARTIAL" ] && rm -f "$DMG_PARTIAL"
    return 0
}
trap cleanup_temp EXIT

# Resolve the identity from the keychain when none was given.
# The identity STRING IS NOT A SECRET — it is stamped into every
# binary it signs and any user can read it back with
# `codesign -dv` — so it is discovered here rather than
# hardcoded to one developer's name or smuggled through a CI
# secret. Only the certificate itself is secret, and that lives
# in the keychain either way. CI imports the .p12 first and then
# lands on the same branch below.
if [ -z "$IDENTITY" ]; then
    found=()
    while IFS= read -r line; do
        [ -n "$line" ] && found+=("$line")
    done < <(security find-identity -v -p codesigning 2>/dev/null \
        | sed -n 's/.*"\(Developer ID Application: [^"]*\)".*/\1/p')

    if [ "${#found[@]}" -eq 1 ]; then
        IDENTITY="${found[0]}"
        echo "==> signing identity: $IDENTITY"
    elif [ "${#found[@]}" -eq 0 ]; then
        IDENTITY="-"
    else
        echo "error: several Developer ID Application identities" \
             "in the keychain — pass --identity with one of:" >&2
        printf '  %s\n' "${found[@]}" >&2
        exit 2
    fi
fi

# Checked here rather than at the notarize step, so an
# unsatisfiable request fails in a second instead of after a
# full release build and sign.
if [ -n "$NOTARY_PROFILE" ] && [ "$IDENTITY" = "-" ]; then
    echo "error: --notarize needs --identity with a Developer ID" \
         "certificate; an ad-hoc signature cannot be notarized" >&2
    exit 2
fi

APP="$OUT/KiwiDesk.app"
MACOS="$APP/Contents/MacOS"
RES="$APP/Contents/Resources"
BUILT="$ROOT/.build/release"

# ---------------------------------------------------------------
# 1. Build

# The platform version is passed explicitly and verified after
# the build: SwiftPM under Xcode 27 stamps the deployment target
# as the SDK (`sdk 14.0`), and AppKit draws the macOS 26 control
# design only for a binary linked against SDK >= 26 (#1499).
# Both numbers have one home — the deployment target is read off
# Package.swift, the SDK off the selected toolchain with
# `--sdk macosx`, since a bare xcrun can answer the
# CommandLineTools SDK.
MIN_OS=$(sed -n 's/.*\.macOS(\.v\([0-9][0-9]*\)).*/\1.0/p' \
    "$ROOT/Package.swift" | head -1)
SDK_VERSION=$(xcrun --sdk macosx --show-sdk-version)
if [ -z "$MIN_OS" ] || [ -z "$SDK_VERSION" ]; then
    echo "error: could not read the deployment target" \
         "(Package.swift) or the SDK version (xcrun)" >&2
    exit 1
fi

if [ "$SKIP_BUILD" -eq 0 ]; then
    echo "==> swift build -c release (macos $MIN_OS, sdk $SDK_VERSION)"
    (cd "$ROOT" && swift build -c release \
        -Xlinker -platform_version -Xlinker macos \
        -Xlinker "$MIN_OS" -Xlinker "$SDK_VERSION")
fi
[ -x "$BUILT/KiwiDesk" ] || {
    echo "error: $BUILT/KiwiDesk missing" >&2; exit 1
}

# Verified on the reused binary too (--skip-build): a stale build
# from before the override is exactly what a packaging run picks
# up. Major.minor only — otool prints the encoded version, which
# may carry a patch component the SDK query does not.
STAMPED_SDK=$(otool -l "$BUILT/KiwiDesk" | awk \
    '/LC_BUILD_VERSION/ {v=1} v && $1 == "sdk" {print $2; exit}')
major_minor() { printf '%s' "$1" | cut -d. -f1,2; }
if [ "$(major_minor "$STAMPED_SDK")" \
    != "$(major_minor "$SDK_VERSION")" ]; then
    echo "error: $BUILT/KiwiDesk is stamped sdk ${STAMPED_SDK:-?}," \
         "the toolchain's SDK is $SDK_VERSION — the binary was" \
         "not linked by this toolchain's ask (#1499; below SDK" \
         "26 it draws pre-macOS-26 controls). Rebuild without" \
         "--skip-build." >&2
    exit 1
fi
echo "    stamp: sdk $STAMPED_SDK (target $MIN_OS)"

# ---------------------------------------------------------------
# 2. Skeleton

echo "==> assembling $APP"
rm -rf "$APP"
mkdir -p "$MACOS" "$RES"
cp "$BUILT/KiwiDesk" "$MACOS/KiwiDesk"

# Resource bundles go in Contents/Resources: the conventional
# place, and the only signable one. `Bundle.module` will NOT find
# them there — see `ResourceBundle.swift`, which is why every
# call site routes through `Bundle.kiwiDeskCore` /
# `Bundle.kiwiDeskGui` instead. Copying them where the generated
# accessor wants them (the bundle root) is not an option:
# codesign refuses it outright with "unsealed contents present in
# the bundle root", leaving `Sealed Resources=none`.
shopt -s nullglob
bundles=("$BUILT"/*.bundle)
shopt -u nullglob
if [ ${#bundles[@]} -eq 0 ]; then
    echo "error: no *.bundle in $BUILT — resources would be" \
         "missing at runtime" >&2
    exit 1
fi
for b in "${bundles[@]}"; do
    cp -R "$b" "$RES/"
    echo "    resource bundle: $(basename "$b")"
done

# The docs `kiwidesk mcp` serves ride the GUI resource bundle
# (#3213). A stale index would ship text that is not this build's.
if ! python3 "$ROOT/scripts/docs-index" --check; then
    echo "error: the bundled docs index is stale — run" \
         "scripts/docs-index and commit the result" >&2
    exit 1
fi

# License texts (#1407, packaging-and-release-build.md). `.txt` so a
# double-click opens TextEdit; `LicenseDocuments.Document` in the
# GUI spells the same two names.
for doc in LICENSE ACKNOWLEDGEMENTS; do
    if [ ! -f "$ROOT/$doc" ]; then
        echo "error: $ROOT/$doc is missing — the bundle may not" \
             "ship without its license texts" >&2
        exit 1
    fi
    cp "$ROOT/$doc" "$RES/$doc.txt"
    echo "    license text: $doc.txt"
done

# Sparkle (#874). SwiftPM LINKS `@rpath/Sparkle.framework/...`
# and embeds nothing — a SwiftPM executable has no bundle to
# embed into — so the framework is copied here and the executable
# is given the rpath that finds it inside the .app.
#
# `ditto`, never `cp -R`: a versioned framework is a nest of
# symlinks (Versions/Current plus the root aliases) and codesign
# refuses one that arrives broken.
#
# The dev path is untouched. SwiftPM puts the framework beside
# the binary in .build, which the linker's own `@loader_path`
# already resolves, so a bare `.build/release/KiwiDesk` keeps running
# without any of this (a device check takes the bundle,
# tests-device-checks.md).
FRAMEWORKS="$APP/Contents/Frameworks"
SPARKLE_SRC="$BUILT/Sparkle.framework"
if [ ! -d "$SPARKLE_SRC" ]; then
    echo "error: $SPARKLE_SRC is missing. The app would build," \
         "launch, and die immediately on a missing @rpath" \
         "framework. Run 'swift build -c release' first." >&2
    exit 1
fi
mkdir -p "$FRAMEWORKS"
ditto "$SPARKLE_SRC" "$FRAMEWORKS/Sparkle.framework"
echo "    framework: Sparkle.framework"

# BEFORE signing, never after: install_name_tool rewrites the
# Mach-O load commands, which invalidates any signature already
# on the binary. Deliberately not guarded with `|| true` — the
# linker does not add this rpath today, and if a toolchain starts
# doing so this call fails loudly and someone looks, which beats
# silently swallowing the one command that makes the app able to
# find its updater.
install_name_tool -add_rpath "@executable_path/../Frameworks" \
    "$MACOS/KiwiDesk"

# ---------------------------------------------------------------
# 3. Icon (#89). One .icon yields both the modern Assets.car
#    renditions and the legacy .icns; actool reports the exact
#    Info.plist keys for them, which step 4 merges in verbatim.

ICON_SRC="$ROOT/assets/AppIcon.icon"
ICON_PLIST="$OUT/icon-partial.plist"
if ACTOOL="$(xcrun -f actool 2>/dev/null)" \
    && [ -d "$ICON_SRC" ]; then
    echo "==> actool $ICON_SRC"
    # Invoke the resolved path: /usr/bin/actool is a shim that
    # exists without Xcode, so probing and invoking must agree.
    "$ACTOOL" "$ICON_SRC" --compile "$RES" --platform macosx \
        --minimum-deployment-target "$MIN_OS" --app-icon AppIcon \
        --output-partial-info-plist "$ICON_PLIST" >/dev/null
elif [ -n "$NOTARY_PROFILE" ] || [ "$ALLOW_NO_ICON" -eq 0 ]; then
    echo "error: actool (Xcode, not just Command Line Tools) or" \
         "$ICON_SRC is missing, so this build would have the" \
         "generic blank icon. Pass --allow-no-icon if that is" \
         "really what you want." >&2
    exit 1
else
    echo "warning: no actool or no $ICON_SRC — building without" \
         "an app icon (--allow-no-icon)" >&2
    : > "$ICON_PLIST"
fi

# ---------------------------------------------------------------
# 4. Info.plist

VERSION_FILE="$ROOT/Sources/KiwiDeskCore/App/KiwiDeskVersion.swift"
VERSION="$(sed -n 's/.*let semantic = "\(.*\)".*/\1/p' \
    "$VERSION_FILE" | head -1)"
# CFBundleVersion accepts only 1-3 dot-separated integers, and
# plutil -lint validates XML, not this. `bump-version.sh` owns
# what a version may be and `ScriptStampTests` pins it — this is
# not a second copy of that rule, and must not restate its shape.
# It stays because the value here was READ OFF DISK rather than
# passed as an argument, so a hand-edited constant reaches this
# script without ever passing that gate.
case "$VERSION" in
    ''|*[!0-9.]*|*..*|.*|*.|*.*.*.*)
    echo "error: '$VERSION' from $VERSION_FILE is not usable as" \
         "CFBundleVersion (1-3 dot-separated integers)" >&2
    exit 1 ;;
esac
# CFBundleLocalizations. Without it macOS resolves the process
# locale to CFBundleDevelopmentRegion on every launch, so the
# language picker's "System default" could never be anything but
# English however complete a catalog was — the bundle claimed to
# speak one language, so that is the one the OS handed back.
# Derived from the shipped catalogs, never re-typed: en.json is on
# disk as the translator manifest, so English is in the list by
# construction rather than by a special case.
LOCALES="$ROOT/Sources/KiwiDeskCore/Resources/Locales"
LOCALE_KEYS=""
for locale_file in "$LOCALES"/*.json; do
    [ -e "$locale_file" ] || continue
    code="$(basename "$locale_file" .json)"
    # A translator worksheet is not a catalog. It belongs in
    # locale-worksheets/, and `extract-keys --check` rejects one
    # here — but that runs from lint, and the documented
    # device-QA path invokes this script direct. Refusing is the
    # point: skipping it would ship a bundle whose plist happens
    # to be right while SwiftPM's .copy carried the worksheet in
    # anyway, and this is the machine where that is invisible.
    case "$code" in
        missing_*)
            echo "error: $locale_file is a translator worksheet," \
                 "not a catalog — move it to locale-worksheets/" \
                 "(see scripts/locale_paths.py)" >&2
            exit 1 ;;
    esac
    LOCALE_KEYS="$LOCALE_KEYS
        <string>$code</string>"
done
if [ -z "$LOCALE_KEYS" ]; then
    echo "error: no locale catalogs under $LOCALES" >&2
    exit 1
fi
# NSHumanReadableCopyright is read off LICENSE — `Licensor:`, the
# `(c)` year, the title line — never typed (#1407). Atoms only: a
# phrase added here is English no catalog sees (localization-core-names.md).
# `|| true`: a no-match grep exits 1, which `set -e` would turn
# into a silent exit ahead of the refusal below.
LICENSE_FILE="$ROOT/LICENSE"
LICENSOR="$(sed -n 's/^Licensor:[[:space:]]*//p' "$LICENSE_FILE" \
    | head -1)"
LICENSE_YEAR="$(grep -o '(c) [0-9][0-9][0-9][0-9]' "$LICENSE_FILE" \
    | head -1 | grep -o '[0-9][0-9][0-9][0-9]' || true)"
LICENSE_NAME="$(head -1 "$LICENSE_FILE")"
if [ -z "$LICENSOR" ] || [ -z "$LICENSE_YEAR" ] \
    || [ -z "$LICENSE_NAME" ]; then
    echo "error: could not read the Licensor, the (c) year or the" \
         "title line from $LICENSE_FILE — NSHumanReadableCopyright" \
         "is derived from them" >&2
    exit 1
fi
COPYRIGHT="© $LICENSE_YEAR $LICENSOR. $LICENSE_NAME."

echo "==> Info.plist (version $VERSION)"

PLIST="$APP/Contents/Info.plist"
cat > "$PLIST" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" \
"http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>KiwiDesk</string>
    <key>CFBundleIdentifier</key>
    <string>com.kiwicanopy.kiwidesk</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleLocalizations</key>
    <array>$LOCALE_KEYS
    </array>
    <key>CFBundleName</key>
    <string>KiwiDesk</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <!-- The gallery's "Add to KiwiDesk" links, kiwidesk://look/<id>
         (#1740); LookLink.scheme names the same scheme. -->
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key>
            <string>com.kiwicanopy.kiwidesk.look</string>
            <key>CFBundleURLSchemes</key>
            <array>
                <string>kiwidesk</string>
            </array>
        </dict>
    </array>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <!-- Launch as an agent: no Dock tile, no menu bar, and the
         app never leaves .accessory at runtime either (see
         "Permanent accessory mode" in docs/design-decisions.md).
         The key is still load-bearing on its own: without it
         every launch would start .regular and flash a Dock tile
         before main.swift set the policy. -->
    <key>LSUIElement</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>$COPYRIGHT</string>
    <!-- Sparkle (#874). Both keys are BAKED INTO EVERY BUILD and
         are therefore permanent: an installed copy only trusts
         updates signed by SUPublicEDKey and only looks at
         SUFeedURL, so changing either reaches nobody who has not
         already updated. The public key is public by
         construction — it ships here — and its private half
         lives only in the maintainer's keychain and in the
         release environment's SPARKLE_PRIVATE_KEY. -->
    <key>SUFeedURL</key>
    <string>https://kiwidesk.kiwicanopy.com/appcast.xml</string>
    <!-- Answer the automatic-check question HERE, because the
         alternative is Sparkle asking it with a modal a few
         seconds after first launch. The ruling, what it gives
         up and what would reopen it are in
         docs/design-decisions.md ▸ "Background update checks
         are on, and there is no switch". Do not unset this key
         without changing that entry first. System profiling
         stays off, which that entry leans on. -->
    <key>SUEnableAutomaticChecks</key>
    <true/>
    <!-- No .pkg updates: KiwiDesk ships none, and the feed is
         unsigned (#3614, packaging-and-release-sparkle-feed.md). -->
    <key>SUAllowsPackageUpdates</key>
    <false/>
    <key>SUPublicEDKey</key>
    <string>ROU/g1Y79H9TFrN8zIvD5Cl8yJKi8BrAicyFUBQ9l9A=</string>
</dict>
</plist>
PLISTEOF

# Merge actool's own icon keys rather than re-typing them.
if [ -s "$ICON_PLIST" ]; then
    /usr/libexec/PlistBuddy -c "Print" "$ICON_PLIST" \
        > /dev/null 2>&1 && {
        while IFS= read -r key; do
            value=$(/usr/libexec/PlistBuddy \
                -c "Print :$key" "$ICON_PLIST")
            /usr/libexec/PlistBuddy \
                -c "Add :$key string $value" "$PLIST" >/dev/null
            echo "    $key = $value"
        done < <(/usr/libexec/PlistBuddy -c "Print" "$ICON_PLIST" \
            | sed -n 's/^ *\([A-Za-z]*\) = .*/\1/p')
    }
    /usr/libexec/PlistBuddy -c "Print :CFBundleIconName" \
        "$PLIST" >/dev/null 2>&1 || {
        echo "error: actool produced a partial plist but no icon" \
             "keys could be merged — its output format changed." \
             "See $ICON_PLIST" >&2
        exit 1
    }
fi
plutil -lint "$PLIST"

# ---------------------------------------------------------------
# 5. Sign

echo "==> codesign (identity: $IDENTITY)"
# A secure timestamp is required for notarization, but an ad-hoc
# signature cannot carry one — so it is requested for every real
# identity and only skipped for "-".
TS=(--timestamp)
if [ "$IDENTITY" = "-" ]; then
    TS=(--timestamp=none)
    echo "    note: ad-hoc — the Accessibility grant will reset" \
         "on every rebuild, and this cannot be notarized."
fi
# Inside-out: nested code must already be sealed when the outer
# bundle is signed, or the outer signature does not cover it.
# Sparkle is four nested signable pieces plus the framework, and
# every one of them has to be sealed before the framework, which
# has to be sealed before the app. Upstream ships ALL of it
# ad-hoc signed with no Team ID (checked against 2.11.0, the
# SwiftPM build), so this is not re-signing over a vendor
# identity — it is the only real signature the nest ever gets,
# and notarization rejects the app if one piece is missed.
#
# A missing piece is a hard error rather than a skip. The set is
# stable for a given Sparkle version, so an absent one means the
# layout moved on a version bump — and a loop that quietly signs
# three of four ships an app that fails notarization on the build
# machine's blind side, which is exactly what
# packaging-and-release-notarization.md ▸ "Every distributable
# artifact needs its OWN ticket" is about.
SPARKLE_FW="$FRAMEWORKS/Sparkle.framework"
# Resolve `Versions/Current` rather than hard-coding `B`: the
# letter is Sparkle's to change, the symlink is not.
# `CDPATH=` because a set CDPATH makes `cd` echo the directory it
# landed in, which would append a second line to this assignment.
# It fails closed either way — the `-e` below then reports a
# layout change — but it would report the wrong problem.
SPARKLE_V="$(CDPATH= cd "$SPARKLE_FW/Versions/Current" && pwd -P)"
for nested in \
    "XPCServices/Downloader.xpc" \
    "XPCServices/Installer.xpc" \
    "Autoupdate" \
    "Updater.app"
do
    if [ ! -e "$SPARKLE_V/$nested" ]; then
        echo "error: $SPARKLE_V/$nested is missing. Sparkle's" \
             "nested layout changed; signing the rest would" \
             "produce an app that fails notarization." >&2
        exit 1
    fi
    codesign --force "${TS[@]}" --options runtime \
        --sign "$IDENTITY" "$SPARKLE_V/$nested"
    echo "    signed: Sparkle.framework/$nested"
done
codesign --force "${TS[@]}" --options runtime \
    --sign "$IDENTITY" "$SPARKLE_FW"
echo "    signed: Sparkle.framework"

for b in "$RES"/*.bundle; do
    [ -e "$b" ] || continue
    codesign --force "${TS[@]}" --options runtime \
        --sign "$IDENTITY" "$b"
done
codesign --force "${TS[@]}" --options runtime \
    --sign "$IDENTITY" "$APP"
codesign --verify --deep --strict "$APP"

# ---------------------------------------------------------------
# 6. Notarize (optional)

# Submit <payload>, wait for the verdict, staple the ticket into
# <staple_target>. Both the .app and the .dmg go through here:
# they are two separate pieces of signed code and Apple tickets
# each one individually — the app's ticket does not travel with
# the image that carries it.
#
# The two arguments are separate because notarytool takes an
# archive while the thing that must end up stapled is the
# original: an .app is submitted as a zip and stapled as a
# bundle, a .dmg is both. Callers own the payload — including
# deleting a temporary one — so that a caller wanting a KEEPABLE
# archive is not fighting this function for it.
notarize_and_staple() {
    payload="$1"
    staple_target="$2"
    submit_log="$OUT/notarytool-$(basename "$staple_target").json"
    echo "==> notarizing $(basename "$staple_target") via keychain" \
         "profile '$NOTARY_PROFILE'"
    # `submit --wait` has historically exited 0 on
    # `status: Invalid`. Without this branch the rejection
    # surfaces as a confusing *stapler* error, and the
    # submission id `notarytool log` needs has already scrolled
    # past in unstructured output.
    # `|| true`: under `set -o pipefail` a non-zero notarytool
    # exit (auth, network, expired profile — all plausible on a
    # first submission) would abort here, before the branch that
    # prints the reason and the log. A timed-out wait takes that
    # branch too, its status not being Accepted; a release waits
    # twice, and both must end inside its job's timeout-minutes.
    xcrun notarytool submit "$payload" \
        --keychain-profile "$NOTARY_PROFILE" --wait --timeout 45m \
        --output-format json | tee "$submit_log" || true
    status="$(sed -n 's/.*"status"[: ]*"\([^"]*\)".*/\1/p' \
        "$submit_log" | tail -1)"
    if [ "$status" != "Accepted" ]; then
        echo "error: notarization of $(basename "$staple_target")" \
             "returned '${status:-unknown}'" >&2
        sub_id="$(sed -n 's/.*"id"[: ]*"\([^"]*\)".*/\1/p' \
            "$submit_log" | tail -1)"
        if [ -n "$sub_id" ]; then
            xcrun notarytool log "$sub_id" \
                --keychain-profile "$NOTARY_PROFILE" >&2 || true
        fi
        exit 1
    fi
    xcrun stapler staple "$staple_target"
    return 0
}

# The staple assertion both packaging steps need, extracted at
# the SECOND copy rather than waiting for the third — the rule
# file names `.pkg` and a Sparkle delta as the ones coming, and
# the harm of two copies is specific: harden one probe and not
# the other and the un-hardened one ships an unticketed artifact
# under a clean name, which is exactly the failure the build
# machine cannot see.
#
# Two ways to arrive here unstapled: no --notarize at all, or a
# --notarize run followed by a bare `--skip-build --dmg`/`--zip`,
# which re-assembles and RE-SIGNS the app (step 2 strips the
# signature, step 5 adds it) and discards the earlier ticket.
# Neither is detectable once the artifact exists — a
# locally-built one carries no quarantine attribute, so it opens
# fine on this machine and only fails after a real download.
#
# Sets ARTIFACT_PATH and ARTIFACT_UNTICKETED rather than echoing
# a result: an `exit 1` inside a command substitution kills only
# the subshell, and stopping the run IS this function's job in
# the --notarize case.
require_stapled_or_rename() {
    # `local`, so the helper cannot leak these into the globals
    # its callers read back (ARTIFACT_PATH / ARTIFACT_UNTICKETED
    # are the deliberate exceptions, and they are the only two).
    local noun="$1"    # "image" / "archive", for the warning
    local verb="$2"    # "package" / "archive", for the error
    local clean="$3"
    local unnotarized="$4"
    ARTIFACT_UNTICKETED=0
    ARTIFACT_PATH="$clean"
    if xcrun stapler validate "$APP" >/dev/null 2>&1; then
        return 0
    fi
    ARTIFACT_UNTICKETED=1
    if [ -n "$NOTARY_PROFILE" ]; then
        echo "error: $APP is not stapled even though step 6" \
             "ran — refusing to $verb it" >&2
        exit 1
    fi
    echo "warning: the app is not notarized, so this $noun is" \
         "for local inspection only — a downloaded copy will be" \
         "refused. Re-run with --notarize <profile>." >&2
    # The FILE says whether it is distributable, not a warning
    # that scrolls away. Otherwise `ls` a week later shows a
    # normally-named release artifact Gatekeeper will reject, and
    # a cask or an upload reaches straight for it.
    ARTIFACT_PATH="$unnotarized"
    return 0
}

# The ad-hoc case already exited during argument handling; this
# function is reached only with a real identity.
if [ -n "$NOTARY_PROFILE" ]; then
    # Assigned to the variable the EXIT handler already knows,
    # never a second copy of the path — renaming it here would
    # otherwise leave the handler quietly cleaning nothing.
    APP_ZIP="$OUT/KiwiDesk-notarize.zip"
    ditto -c -k --keepParent "$APP" "$APP_ZIP"
    notarize_and_staple "$APP_ZIP" "$APP"
    rm -f "$APP_ZIP"
    APP_ZIP=""
    # The .app's OWN ticket, asserted here rather than only as a
    # side effect of packaging. Step 7 makes the identical
    # assertion about the .dmg immediately after ticketing it —
    # but the equivalent for the bundle only ran if --dmg or
    # --zip was also passed, so `--notarize` on its own never
    # checked the one artifact the whole submission was for.
    xcrun stapler validate "$APP" >/dev/null || {
        echo "error: $APP has no stapled ticket after" \
             "notarization — it would fail offline" >&2
        exit 1
    }
    # Local assessment only — NOT the verdict a downloader gets.
    # `spctl --assess` is satisfied by an online lookup, so it
    # answers "accepted" for a notarized-but-unstapled artifact;
    # the ticket being physically attached is what buys the
    # offline pass, and only `stapler validate` proves that. For
    # the real download verdict see the quarantine recipe in
    # .claude/rules/packaging-and-release-notarization.md.
    spctl -a -vvv -t exec "$APP" 2>&1 | sed 's/^/    /'
fi

# ---------------------------------------------------------------
# 7. Disk image (optional)
#
# For the website download only — a Homebrew cask installs from a
# .zip and never sees this. Built AFTER step 6 on purpose: the
# image should carry an already-stapled app, so that unpacking it
# yields a bundle that passes Gatekeeper offline on its own.

if [ "$MAKE_DMG" -eq 1 ]; then
    # Assemble under a partial name and rename only once the
    # image is stapled. A failure between here and there would
    # otherwise leave a correctly-named, plausibly-sized, signed
    # but TICKETLESS image at the path a release upload reads —
    # and nothing on disk says it is bad.
    # The suffix stays `.dmg`: hdiutil APPENDS .dmg to an output
    # path that lacks it, so a `$DMG.partial` name would silently
    # produce `$DMG.partial.dmg` and everything downstream would
    # then act on a file that does not exist.
    DMG_PARTIAL="$OUT/KiwiDesk-$VERSION-partial.dmg"
    STAGE="$OUT/dmg-staging"

    # Asserts what the comment above claims, rather than trusting
    # the caller's flag order.
    require_stapled_or_rename "image" "package" \
        "$OUT/KiwiDesk-$VERSION.dmg" \
        "$OUT/KiwiDesk-$VERSION-unnotarized.dmg"
    DMG="$ARTIFACT_PATH"
    DMG_UNTICKETED="$ARTIFACT_UNTICKETED"

    echo "==> building $DMG"
    # Held until the running step ends, or it writes on into a folder
    # `cleanup_temp` has just deleted. Seconds here; notarizing below
    # takes many minutes, so there a signal ends the script at once.
    trap 'exit 129' HUP
    trap 'exit 143' TERM
    rm -rf "$STAGE"
    mkdir -p "$STAGE"
    # ditto, not cp -R: this copies a signed bundle, and cp is
    # not obliged to carry every extended attribute across.
    ditto "$APP" "$STAGE/KiwiDesk.app"
    # The drag-to-install convention. Cosmetic only — no window
    # background or icon layout, which would need an AppleScript
    # pass over the mounted volume.
    ln -s /Applications "$STAGE/Applications"
    rm -f "$DMG" "$DMG_PARTIAL"
    hdiutil create -volname "KiwiDesk" -srcfolder "$STAGE" \
        -fs HFS+ -format UDZO -ov "$DMG_PARTIAL" >/dev/null
    rm -rf "$STAGE"
    trap - HUP TERM

    if [ "$IDENTITY" = "-" ]; then
        echo "warning: ad-hoc identity — the disk image is left" \
             "unsigned and will trip Gatekeeper on download" >&2
    else
        codesign --force --timestamp --sign "$IDENTITY" \
            "$DMG_PARTIAL"
    fi

    if [ -n "$NOTARY_PROFILE" ]; then
        notarize_and_staple "$DMG_PARTIAL" "$DMG_PARTIAL"
    fi
    mv "$DMG_PARTIAL" "$DMG"
    DMG_PARTIAL=""

    if [ -n "$NOTARY_PROFILE" ]; then
        # The image is the artifact this whole two-submission
        # design exists to attach a ticket to, so verify the
        # ticket is really on it rather than trusting spctl,
        # which an online lookup alone can satisfy.
        xcrun stapler validate "$DMG" >/dev/null || {
            echo "error: $DMG has no stapled ticket after" \
                 "notarization — it would fail offline" >&2
            exit 1
        }
        # -t open, not -t exec: the download is opened, not run,
        # and primary-signature is the context Gatekeeper uses
        # for a quarantined disk image. Local assessment only —
        # see the note in step 6.
        spctl -a -vvv -t open \
            --context context:primary-signature "$DMG" 2>&1 \
            | sed 's/^/    /'
    fi
fi

# ---------------------------------------------------------------
# 8. Distribution archive (optional)
#
# What the Homebrew cask installs from (#105) and what the release
# workflow attaches to a release (#32).
#
# THE ARCHIVE ITSELF CARRIES NO TICKET, and that is not an
# oversight in the "every distributable artifact needs its own
# ticket" rule — it is the one artifact type the rule cannot
# reach. A .dmg is signed code, so Apple can ticket it; a .zip is
# a container with nowhere to put a signature, so `stapler` has no
# target. The ticket therefore travels on the .app INSIDE, which
# is why this runs after step 6 and refuses to build otherwise.
#
# Built fresh here, never by keeping the archive step 6 submits:
# that one is made BEFORE the staple by construction — it is the
# thing submitted FOR the ticket — so shipping it would strand
# every downloader with an unticketed bundle while looking
# identical on this machine.

if [ "$MAKE_ZIP" -eq 1 ]; then
    require_stapled_or_rename "archive" "archive" \
        "$OUT/KiwiDesk-$VERSION.zip" \
        "$OUT/KiwiDesk-$VERSION-unnotarized.zip"
    ZIP="$ARTIFACT_PATH"
    ZIP_UNTICKETED="$ARTIFACT_UNTICKETED"

    echo "==> building $ZIP"
    rm -f "$ZIP"
    # ditto, not `zip`: this archives a signed bundle, and only
    # ditto is obliged to preserve the extended attributes and
    # symlinks the signature is computed over. --keepParent so the
    # archive expands to KiwiDesk.app, not its contents.
    ditto -c -k --keepParent "$APP" "$ZIP"
fi

echo
echo "built $APP"
echo "  run:  open \"$APP\""
echo "  cli:  $MACOS/KiwiDesk --version"
if [ "$MAKE_DMG" -eq 1 ]; then
    if [ "$DMG_UNTICKETED" -eq 1 ]; then
        echo "  dmg:  $DMG  (NOT notarized — do not distribute)"
    else
        echo "  dmg:  $DMG"
    fi
fi
if [ "$MAKE_ZIP" -eq 1 ]; then
    if [ "$ZIP_UNTICKETED" -eq 1 ]; then
        echo "  zip:  $ZIP  (NOT notarized — do not distribute)"
    else
        echo "  zip:  $ZIP"
    fi
fi
exit 0
