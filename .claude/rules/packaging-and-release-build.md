---
paths:
  - "scripts/build-app.sh"
  - "Package.swift"
  - "scripts/read-plist-key"
  - "Vendor/**"
  - "Sources/KiwiDesk/LicenseDocuments*.swift"
---

# Packaging: building and signing the `.app`

Part of [packaging-and-release.md](packaging-and-release.md),
which holds the family's shared rules and its index.

## Building the `.app`

`./scripts/build-app.sh` (#89). SwiftPM cannot emit a bundle, so
this assembles one from the release build, compiles
`assets/AppIcon.icon` through `actool`, and signs it.

Nothing it writes is a second copy: the version is read from
`KiwiDeskVersion.swift` and the two icon keys come from actool's
own partial plist. The **deployment target is typed in two
places** — `Package.swift`, the one a build enforces, and the
plist's `LSMinimumSystemVersion`, which stays a literal because
`scripts/read-plist-key` reads it raw for the appcast, the site
and `release.yml` — with actool's flag and the linker's platform
version DERIVED from `Package.swift` (#1499), and
`BuildStampTests` pins the plist's floor equal to the manifest's
target, so a raise to macOS 15 that touches one and not the
other reds rather than shipping an app declaring a lower minimum
than it runs on.

**The release build's SDK stamp is asked for and then verified
(#1499).** SwiftPM under Xcode 27 (observed on 27.0 `27A266a`,
2026-09-16) stamps the deployment target as the SDK —
`LC_BUILD_VERSION` reads `sdk 14.0` — and AppKit applies
the macOS 26 control design only to a binary linked against SDK
>= 26, so the bundle draws pre-26 pop-ups and buttons and the
defect reads as a Settings regression on the device, never as a
build failure (the owner read it as one during the #1436 eyeball
before the stamps were compared). `build-app.sh` therefore passes
`-platform_version macos <target> <sdk>` on its `swift build`,
the target DERIVED from `Package.swift` (the one enforced copy of
the three above) and the SDK from
`xcrun --sdk macosx --show-sdk-version`, and then reads the stamp
back with `otool -l` and refuses a
major.minor mismatch — on the reused binary of `--skip-build`
too, since a stale build is exactly what a packaging run picks
up. The re-read is the point, not the flag: passing an override
guards nothing if a toolchain ignores it, and this rule file's
premise is that the build machine is where a failure is
invisible. `BuildStampTests` pins the override on the build line,
the two derivation homes and the verification's order, and RUNS
the verification block against a real Mach-O for both verdicts.
`build-app.sh` is the ONE home of the ask and its re-read: the
other two `swift build -c release` sites — `scripts/release.sh`'s
gate and `ci.yml`'s release job — are compile gates whose binary
nothing ships, so they take no override (an override with no
re-read behind it guards nothing). CI and the release job build
with Xcode 27 since #1500 — the toolchain whose SwiftPM stamp this
guard exists for, so a runner-image bump reaches it here first.

**An `xcrun` read of the SDK in the build path names it
(`--sdk macosx`).** A bare `xcrun` answers the CommandLineTools
SDK once those tools are newer than the selected Xcode, and
`xcodebuild` then refuses that SDK (observed 2026-11-02, CLT 27.2
beside Xcode 27.1). A tool lookup (`xcrun -f actool`,
`notarytool`, `stapler`) reads no SDK and takes no flag.

**The plist must declare `CFBundleLocalizations`, derived from
`Sources/KiwiDeskCore/Resources/Locales`.** A bundle that names
one localization gets that one back: macOS resolves the process
locale to `CFBundleDevelopmentRegion` and every shipped catalog
becomes unreachable except by picking it by hand in Settings
(#659). Nothing crashes and nothing logs, and it cannot reproduce
under `swift run`, which has no plist at all — so the only signal
is a user reporting the app is English. `AppPlistLocalizationTests`
holds both halves: that the key is there, and that its array is
the glob's expansion rather than a typed list that would go stale
on the next locale.

**The bundle carries its license texts, and a third-party
component that joins the bundle adds its notice to
`ACKNOWLEDGEMENTS` verbatim in the same change** (#1407). The
ruling — a copy of the Licensed Work owes the license and the
notices, and About is where a user reaches them — is
`docs/design-decisions.md` ▸ *Source-available from 1.3.0*'s;
this is the mechanism. The script copies `LICENSE` and
`ACKNOWLEDGEMENTS` into `Contents/Resources` as `.txt` before the
seal, refusing rather than skipping a missing source, and
`NSHumanReadableCopyright` is read off `LICENSE`'s `Licensor:`
parameter, `(c)` year and title line rather than typed — atoms
only, since a phrase composed there is English no catalog sees.
`LicensePackagingTests` holds the order, the refusal, the
derivation run against the real file, and the notice obligation
with its roster DERIVED — every `Vendor/*` directory and every
`Package.resolved` pin, each resolved to the LICENSE SwiftPM
fetched — so a dependency added without its notice reds rather
than slipping past a hand-kept list; it is also why `LICENSE`
left `.github/ci-ignore.txt`. Settings ▸ About opens the texts by
those names: `LicenseDocuments.Document` is the GUI's roster and
`LicenseDocumentsTests` pins it equal to the script's `for doc
in` list, so a rename on either side moves the other or reds.
Third-party TEST data is no bundle component: it stays under
`Tests/` with its license beside it, never in `Vendor/*`, whose
every directory the roster derives (#1883, `AXDumpCorpusTests` ▸
`noticeBesideTheData`).

It **discovers the signing identity** from the keychain. That
string is not a secret (any user can read it out of a shipped
binary with `codesign -dv`), so it is never hardcoded to a
developer's name nor passed through a CI secret; only the
certificate is secret, and it lives in the keychain. With no
certificate present it falls back to ad-hoc, so a contributor can
still build. `--identity` overrides; `--notarize <profile>` takes
a `notarytool` keychain profile the developer created themselves.
`--dmg` additionally wraps the result in a disk image for the
website download — the cask installs from a `.zip` and never
needs one.

**Signing is inside-out over the whole nest, and the order is
the obligation.** The bundle carries `Resources/*.bundle` and,
since #874, `Contents/Frameworks/Sparkle.framework` — which is
itself four signable pieces (both XPC services, `Autoupdate`,
`Updater.app`) before the framework, before the app. Every rule
below is held by `SparklePackagingTests`, which pins the order in
the script rather than the behaviour, a shell script being
untestable without a signing identity:

- **A nested piece that is missing is a hard error, never a
  skip.** The set is stable for a Sparkle version, so an absent
  one means the layout moved on a bump — and a loop that quietly
  signs three of four ships an app that fails notarization days
  later, from a build that verified perfectly here.
- **The framework is copied and the executable's rpath written
  BEFORE any signing.** `install_name_tool` rewrites the Mach-O
  load commands, so running it afterwards invalidates the
  signature it comes after. SwiftPM links Sparkle and embeds
  nothing, so a bundle without that copy launches and dies on a
  missing `@rpath`.
- **A vendor framework's own signature is not something to
  preserve.** Sparkle ships ad-hoc signed with no Team ID
  (checked against 2.11.0, the SwiftPM build), so ours is the
  only real signature the nest gets. A future dependency that
  arrives properly signed is a different case — weigh it then
  rather than inheriting this sentence.
