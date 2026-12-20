---
paths:
  - "scripts/build-app.sh"
  - "scripts/appcast-sync"
  - "scripts/changelog-sync"
  - "scripts/protect-main.sh"
  - "scripts/release.sh"
  - "scripts/ci-passed"
  - "scripts/ci-release-only"
  - "scripts/bump-version.sh"
  - "scripts/install-hooks.sh"
  - "scripts/update-nix-source.py"
  - "scripts/check-homebrew-cask.py"
  - "scripts/pre-commit"
  - "scripts/gate-lock"
  - "scripts/prune-builds"
  - "scripts/prune-tmpdir"
  - "scripts/resolve-packages"
  - "Package.swift"
  - ".github/workflows/**"
  - "plugins/**"
  - "Sources/KiwiDesk/MCP/MCPInvocation.swift"
  - "**/ResourceBundle*.swift"
---

# Packaging, signing & release

Canonical for this subsystem (AGENTS.md §5 indexes it).


## The architecture claim travels with the build

**A published requirement naming an architecture is a claim about
the artifact, so it moves in the same change set as anything that
could change what the artifact runs on.** Since #904 several
surfaces say *Apple silicon* — find them with
`grep -rn "Apple silicon" README.md docs/ site/src/`, rather
than trusting a list here that drifts the moment a seventh
surface says it. They say it because `build-app.sh` passes no
arch flag while the release workflow builds on an arm64 runner —
two facts with nothing connecting them and no guard over
either.

The asymmetry is what earns the rule. While the cask was the only
install path its `depends_on arch: :arm64` refused an Intel
machine outright; a promoted download has no such gate, so the
sentence on the page IS the gate. Ship a universal binary and six
places quietly under-promise; move to an Intel runner and they
lie, in the direction that hands a stranger an app that will not
launch.

So: changing the arch the release builds for is not done until
those readers are changed with it. `docs/design-decisions.md` ▸
*Two install paths* owns why the download exists; this owns what
it must keep telling the truth about.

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

**Every workflow selects the one Xcode `release.yml`'s `XCODE`
names** (`XcodePinParityTests`). The release pin follows the
toolchain the tree is developed on and may name a pre-GA build
only while the tree is developed on it; it moves to the GA build
once the runner image ships one. CI's jobs may fall back to the
image's default, and say so with a `::warning::`; `release.yml`
never falls back. The pin holds a major.minor: the build behind
the image's symlink is recorded only by `xcodebuild -version` in
the job log.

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

**`SUFeedURL` and `SUPublicEDKey` are permanent from the first
build that ships them.** An installed copy looks at no other feed
and trusts no other key, so changing either reaches nobody who
has not already updated — and losing the EdDSA private half
strands every installed copy with no recovery. It belongs
wherever the Developer ID certificate belongs, and in the
`SPARKLE_PRIVATE_KEY` actions secret. **Leave
`SUEnableAutomaticChecks` set.** `docs/design-decisions.md` ▸
*Background update checks are on, and there is no switch* is the
ruling, and unsetting the key is what changes it.

**Leave `SUAllowsPackageUpdates` off while the feed is unsigned
(#3614).** `appcast-sync` offers only a `.zip`
(`AppcastParserTests`), so an installed copy refuses a package
update whatever the feed claims (`SparklePackagingTests` ▸
`packageUpdatesAreRefused`; Sparkle 2.11.0 and later, an older copy
ignores the key). The INSTALLED copy's key decides, and Sparkle
picks the newest item before it refuses, so a `.pkg` at the top of
the feed fails every check on a copy that still has the key. A move
to `.pkg` therefore first ships a `.zip` update that drops the key,
keeps that item in the feed, and gives each `.pkg` item a
`sparkle:minimumUpdateVersion` at that release.

**A build must not ship a feed URL that 404s.** The plist keys
and the appcast that answers them are one shipping decision, so a
release cut between the two halves advertises an update channel
that errors on click. Either both are in the tag, or neither.
So a feed with no offerable release renders an itemless channel
rather than no file: an itemless channel is a well-formed
"nothing newer" — confirmed against Sparkle 2.9.6, whose
`SUAppcast` parses it and reaches `SUNoUpdateError`, silent on a
background check — where a missing file is an error dialog.

**The feed is written from PUBLISHED releases, never from the
draft.** `release.yml` drafts, and a draft's asset URL is
unfetchable without auth, so an item written at tag time
advertises an update every installed copy fails to download for
as long as the highlights take to curate. `appcast-sync` reads
the releases API and skips anything still a draft;
`.github/workflows/changelog.yml` runs it on `release:
published`, alongside the notes it shares a corpus with.
`.claude/rules/site.md` owns the generated file itself.

**A typed release's item carries its notes twice: as HTML and as
data (#1542).** The `<description>` HTML stays, because every
client before KiwiDesk's own update window renders only that;
beside it, one `kiwidesk:notes` element holds the same
`changelog.json` entry as versioned JSON (`NOTES_FORMAT`), which
Sparkle hands the app through `SUAppcastItem.propertiesDictionary`
under that qualified name. Both come from the one entry in one
run, so they cannot describe different notes, and an entry whose
sections are untyped (a release before 2.0.0, or a body
`changelog-sync` could not parse) carries the HTML alone (the writer is held by
`AppcastStructuredNotesTests`; Sparkle's keying and the window's
reading by `UpdateWindowRoutingTests`, over Sparkle's own reader). That element's NAME is a permanent contract from the
first build that reads it, like `SUFeedURL`: Sparkle keys it by
the prefixed name as written, so a renamed prefix empties every
shipped window. The window's copy of the name and of the formats
it knows is held to `appcast-sync` by a parity test that runs the
script, never by a hand-typed literal.

The document must grow without breaking a shipped window. A new
section type does NOT bump `NOTES_FORMAT`, so a window must show
a type it does not know as a group under its `title` — the one
thing `title` is for, since a known type is named by the window
in the reader's language — and must ignore keys it does not
know. `NOTES_FORMAT` bumps only when an existing field changes
meaning or goes away. A window that cannot read one item's notes
(an unknown format, malformed JSON) must drop that version alone
from the merged view and point at its full release notes, falling
back to the one-sentence notes link only when the NEWEST item
cannot be read. The feed is that view's only source: a published
release the three clauses below keep out of the feed is missing
from it too, and the notes link is what covers it.

**A published release is announced on Discord from the same
curated block (#1627), and only once a reader can get it
(#2521).** The post waits for the release sync PR to MERGE and
for the site that merge deploys to SERVE the release:
`.github/workflows/release-announce.yml` runs on that merge's
push to `main` and waits for the bundle's `SUFeedURL` to list
the version before `scripts/discord-announce` posts. Posting
from the sync workflow put v3.2.0's post out while its PR was
still open, so "Check for Updates" from the post answered "up to
date" and the notes page lacked the release. The sync job decides
which merges post: on `release: published`, or on a dispatch that
sets `announce` — how a release whose body was refused at
publication gets its post once the body is fixed — it writes an
`Announce-Release: <tag>` line into the PR body and passes that
body to the auto-merge arming as the squash commit's body, never
leaving it to a repository default; the line alone names the tag.
A plain rebuild writes none and never posts. Where no merge can
carry the ask — the `github.token` fallback, whose merge fires no
push workflow, or a tag with nothing left to sync — the sync job
says so in a notice, and a dispatch of the announce workflow
posts the tag behind the same feed wait. The script reads the
body through `changelog-sync`'s parser, never the generated list,
and it may not fail a run a re-run would post again: the post
step continues on error, and an unset
`DISCORD_RELEASE_WEBHOOK` skips with a notice
(`DiscordAnnounceTests`, `DiscordAnnounceWorkflowTests`). The
webhook URL is the secret, so nothing prints it. A block with
Spotlight rows posts the rows and not its sections; an uncut post
closes on its changes counted in a sentence, a cut one on the line
naming what was cut, both on how to get the update; no post
carries a download link, and a release with an image posts it as
the embed's image
(`DiscordAnnounceSpotlightTests`, `DiscordAnnounceTests`,
`ReleaseImageTests`).

**Three clauses decide whether a release enters the feed, and
`scripts/appcast-sync` names the one that failed:** it is
published; it carries exactly one distributable `.zip`, never a
`-unnotarized.zip` that Sparkle downloads in full and then
refuses; and that archive has a `.edsig` sidecar.

**Those clauses count `.zip` assets, and widening them is what
must not happen.** `archive_asset` filters to `.zip` before it
counts, so an artifact of any other type — the promoted disk
image first — never reaches the ambiguity refusal, and a release
carrying one is the ordinary shape rather than a condition to
relax. `AppcastParserTests` holds both halves: the refusal it
must keep, and the image-beside-the-archive case it must never
fire on. The feed is also not the only reader of a release's
asset list, so an artifact added to a release answers to every
one of them — `.github/workflows/nix.yml` selects the archive by
exact name (`NixSourceUpdateTests`), which is what makes a third
asset harmless there. The Homebrew cask's `url` names the archive
too, so renaming the release ZIP owes a Homebrew/homebrew-cask PR
changing that `url` in step.

No version cutoff is written anywhere and none should be — the
releases
that predate the updater have no sidecar and fall out of the feed
as a consequence of the data rather than of a number someone has
to remember. `AppcastParserTests` pins each refusal.

**The signature is produced where the bytes are, and travels as a
sidecar** (`AppcastSigningWorkflowTests` and
`AppcastPublishWorkflowTests`, and `SparkleKeyDerivationTests`
for the key check below)**.** `release.yml` signs the archive it
has just built and attaches `<archive>.edsig` to the release;
the sync job reads it there.
That split is what lets the feed be written by a job that never
holds the private key, and it is why the sidecar is renamed and
dropped in step with the archive it signs — the two are paired by
name.

**Prove the key is THE key before signing with it.** Signing and
then verifying with the same key shows the secret is
self-consistent and nothing more — a valid but wrong key passes,
and the first person offered the update is the one who finds out.
`release.yml` derives the public half
(`scripts/sparkle-public-key.js`) and refuses to sign unless it
equals the `SUPublicEDKey` the packager ships.

**Sign with `--ed-key-file -`, never `-s`.** `sign_update` 2.9.6
refuses `-s` outright for a key in the current format, after
printing a deprecation warning that reads like a warning rather
than a failure; the key stanza reaches the tool on stdin
instead. Verify what was signed before shipping it — the tool's
`--verify` exits non-zero on a bad signature, and a signature no
installed copy accepts is an update that fails on every user's
machine and nowhere else.

Whether a built artifact may be *published* is a separate,
product decision: see "No distribution channel without an update
path" in `docs/design-decisions.md`.

## Every distributable artifact needs its OWN ticket

And this cannot be caught on the machine that built it. A disk
image is a separate piece of signed code from the app inside it:
notarizing the app does not cover the `.dmg` carrying it, so
`--notarize --dmg` submits **twice** and staples each.

Like the `Bundle.module` trap below, the build machine is the one
place the failure is invisible — a locally-built image carries no
`com.apple.quarantine` attribute, so it mounts and runs perfectly
here and only says "KiwiDesk is damaged and can't be opened"
after a real download.

**`spctl` is not the check.** `spctl --assess` is satisfied by an
*online* notarization lookup, so it answers `accepted` for an
artifact that was notarized but never stapled — which then fails
on a machine that is offline or behind a captive portal. Only
`xcrun stapler validate` proves the ticket is physically
attached.

**Verify by stamping quarantine on a copy:**

```bash
xattr -w com.apple.quarantine "0081;0;Safari;$(uuidgen)" <artifact>
```

Mount it, then `stapler validate` plus `spctl -a -vvv -t open
--context context:primary-signature` on the image and `-t exec`
on the app inside (image and app need different `spctl`
invocations).

Companion rule: **an archive meant for distribution is created
AFTER stapling, never reused from the notarization payload** —
the zip submitted to Apple is made pre-staple by construction, so
shipping it would strand every user with an unticketed bundle.
Applies to any artifact type added later (`.pkg`, the cask's
`.zip`, a Sparkle delta). `--zip` is the cask's archive and obeys
it: built after step 6, and refusing an unstapled bundle the way
`--dmg` does.

**An archive is the one artifact that carries no ticket of its
own, and that is not a loophole in the rule above.** A disk image
is signed code, so Apple can ticket it; a `.zip` is a container
with nowhere to put a signature, so `stapler` has no target to
staple to. The ticket therefore rides on the `.app` **inside** —
which is exactly why the archive must be built after the staple
rather than before it, and why a `--zip` run that cannot find a
stapled bundle names its output `-unnotarized.zip` instead of
producing something an upload would reach for.

**Attach every artifact the release builds (#968).**
`release.yml` asks `build-app.sh` for both — the archive the
cask installs and Sparkle downloads, and the disk image a
promoted download points at — and an artifact built and not
attached is invisible: the run is green, the notarization
succeeded, and the draft simply lacks a download nobody misses
until a link points at it. `ReleaseArtifactWorkflowTests`
reads the list off the build step's own argument array rather
than restating it, and holds each flag it finds to four things:
a step locates it, the draft step is handed that step's path,
the upload set carries it, and the superseded-asset cleanup
routes it. That last one is not a nicety — every artifact
carries the `-unnotarized` rename, so one attached and not
cleaned up leaves a draft offering both names — and which of the
two a person reaches for is not something to find out. **Read the
consuming side's rename once**, per artifact rather than per
copy: the workflow's `sibling_of` is that one reading, and the
per-artifact `case` block it replaced was already the second.

## Cutting a release (#32)

**Before phase A of a MINOR or MAJOR release, profile the test run
against the previous release's baseline** (owner ruling
2026-10-01, #1868 ▸ Ruling) through the `profile-tests` skill — on
demand otherwise, never on a schedule. A regression its step 5
names is the release's to explain before the cut, since the next
one will not remember which commit did it. A patch release skips
it. The baseline is the owner's machine's and
lives privately in `plan/`, so the obligation is the owner's
session's; a contributor's PR owes none of it.

**Cut every release with `scripts/release.sh <version>`.** The
git tag and `KiwiDeskVersion.semantic` are two hand-written copies
of one number, and that script stamps the constant *before*
creating the tag so the two cannot disagree. A tag pushed by hand
ships a binary whose `--version` names a release it is not —
nothing about the artifact looks wrong, and the mistake is only
legible to someone who already knows the real answer. The "Verify
the tag matches the binary" step in
`.github/workflows/release.yml` is the guard; it costs a re-tag
when it fires, against a mislabelled download when it does not
exist.

**`release.sh` must never push `main`; the stamp gets there
through a PR and the tag is cut on a second run.**
`ReleasePushSeamTests` holds the first half. `scripts/protect-main.sh`
applied #487's ruleset with `enforce_admins` TRUE — observed
2026-08-18 refusing a release push with `GH006: Protected branch
update failed` — so nothing pushes `main` directly and no one,
the owner included, can bypass that. `release.sh`
therefore runs twice on the same command: phase A stamps, gates,
commits onto `chore/stamp-<version>`, pushes that branch and
opens its PR; phase B, on a synced `main` after the merge, gates
again and pushes **only** the tag. It never attempts a push of
`main` at all.

Write the two phases as one script rather than two, and let it
pick the phase from whether the stamp changed anything — asked of
`git`, never by re-reading `KiwiDeskVersion.swift`, which
`bump-version.sh` is the one owner of. The reason this is a rule
and not a convenience: the stamps for 0.9.1, 0.9.5 and 0.9.6 each
reached `main` on a branch opened *by hand* after the script had
already failed at its push, three releases in a row rescuing the
same failure from memory. A release procedure that is only
correct when the operator remembers to deviate from it is the
thing being fixed here.

**The gate takes CI's word for the suite, and only
`scripts/ci-passed` says what that word is (#4101).** On a pass
`release.sh` runs `swift build` and the lint locally, after the
stamp, since the stamped tree itself has met no CI. The script
reads the suite jobs' own results: the run's conclusion and the
required `Build, Lint & Test` check are both green when the filter
skipped every macOS job. A skip counts only by the mark it left, a
step of the `changes` job: ignored paths pass the question to the
parent, and a tree its pull request passed (#4012) is asked about on
that pull request again. **A new reason for a push to `main` to skip
the suite gets its own mark, and `ci-passed` learns it in the same
change**; a skip without a known one refuses the cut, as do red,
cancelled, unfinished and missing. Only GitHub not answering falls back to the whole local gate, so never turn a
refusal into that exit. A job `ci.yml` gates on the filter joins
the script's `REQUIRED` in the same change (`CiPassedTests` ▸
`requiredJobsAreCis`; `ReleaseCutTests` runs both phases on a
scratch repository).

**Phase B skips its gate only on an exact tree match, and fails
closed.** Phase A records `HEAD^{tree}` once its gate passed and
phase B compares against it; on a mismatch phase B runs the same
gate, CI's answer included, on its own HEAD.

Key the skip on the tree hash and nothing weaker. A version
match or a timestamp would skip on a tree nothing had verified; a
squash merge of only the stamp
reproduces phase A's tree exactly, and any other commit landing
between changes the hash so the gate runs. Write no record on a
`--skip-verify` run — it attests to nothing — and treat a
missing, empty or unreadable record as "run the gate".
`ReleaseGateSkipTests` holds that shape, `ReleaseCutTests` what
both phases then do.

**A version is three integers — no prerelease suffix.** `0.9.0-rc1`
is valid SemVer and cannot be a `CFBundleVersion`, which takes 1-3
dot-separated integers and nothing else. Both `bump-version.sh`
and `build-app.sh` enforce a shape, and the *narrower* one has to
run first: the packager only sees the version after
`scripts/release.sh` has pushed the tag, and a fetched tag cannot
be withdrawn. So widening what `bump-version.sh` accepts, without
widening what `build-app.sh` can package, buys a release that
fails on the far side of the one irreversible step.
`ScriptStampTests` holds the accepted shape.

**Its verification gate has two ship-grade copies, and a change to
what either copies updates it.** They are the copies where running
a *stale* gate ships an artifact. `scripts/release.sh` mirrors the
`verify-gate` skill, which AGENTS.md §3 gives the procedure: the
skill's single run, its tests and release build left to CI's jobs
when `ci-passed` vouches for them, pinned to
`SKILL.md` by `VerifyGateParityTests`, which derives the command
list from it. `release.yml` mirrors ci.yml's test split: it re-runs
the gate against a pushed tag — the copy that
catches a tag pushed by hand, which never met the script's (#487;
branch protection cannot see tags, so the workflow is the only gate
such a tag passes) — as a hand copy of ci.yml's parallel split
(#3108): a `gate` job for the cheap refusals, one test job per test
product with both its `ExecTests` partitions, the skill's other
fast-loop steps in a test job, and the release job `needs:` the
gate and every test job, unconditionally.
`ReleaseTestPartitionParityTests` holds those shapes, the partitions
to ci.yml's and the products to `Package.swift` — partitions only,
never flags, so the ratchet difference below stays legal — and
refuses the ratchet on the tag path. Keep it a copy: a
`workflow_call` share renames ci.yml's required checks to
"caller / job", and the two must differ (strict Xcode, no ratchet,
the vetted SHA, no `changes` filter). Extend those suites before
shipping a further copy, and at a *third* ship-grade copy weigh one
sealed verify script every copy calls over another scanner (the
same past-two-mirrors escalation parity-tests.md applies to field
lists).

The tag's test jobs carry one named exemption: no `swift build -c
release`. The obligation it leans on — **the release job must keep
a `-c release` compile ahead of any submission or draft**; today
that is `build-app.sh`'s first act — is what lets the pipeline
still refuse a tree that cannot build release without paying the
same compile twice in sequence.

**A job downstream of `gate` checks out
`needs.gate.outputs.sha`, never a ref name.** A tag name is
re-resolved against the remote at each job's own start, so by
name a single-job re-run — or a tag deleted and re-pushed
mid-run — hands the job a tree the gate never saw. The release
job's checkout comment carries the full argument, and its
assertion that the checkout resolved the pin is what refuses a
run whose pin broke; a future publish job (a tap bump, a Sparkle
appcast) copies its shape, not ci.yml's `github.ref` template.

**Stamp the commit at build time; never check one in.** A commit
cannot contain its own SHA, so a bump made while the release
commit is still being written can only name that commit's
*parent* — which is what shipped until #32, reliably off by one
and wrong in the direction that looks right. `bump-version.sh`
therefore writes `"unknown"`, and `--stamp-commit` writes the real
one from the workflow, where HEAD *is* the tagged commit. Anything
needing that stamp calls the script: a second `sed` over
`KiwiDeskVersion.swift` would be a second owner of the file's
shape.

**Signing credentials are optional to the workflow, by
construction.** Absent a certificate it falls through to the same
ad-hoc branch a contributor's machine takes, so the pipeline can
be exercised before any credential exists — and the artifact it
produces says `-unnotarized` in its own filename rather than
relying on a log line. As of 2026-07 GitHub does not expose
`secrets` to a step-level `if`, so their presence is lifted into a
step output first; a future gate on a new credential extends that
step rather than reaching for `secrets` in a condition that
silently reads empty.

**A release's image goes in before the cut**: put the square
image at `site/public/releases/<version>.png` on `main` before
`release.sh` phase A. Both phases refuse to cut without it, and a
release that goes without an image says so with `--no-image`
(`ReleaseImageCutTests` ▸ `cutRefusesWithoutImage`): a sync run
before the image lands posts to Discord without it, and that post
cannot be edited. A patch cut normally passes `--no-image` in both
phases. For a minor or major release the flag is the owner's call:
an agent that meets the refusal asks, and never adds the flag
itself. `release.yml` then opens the draft with
`changelog-sync --image-line`'s line, the sync writes the entry's
`image` from the tree it checks out, and `discord-announce` posts
it; the feed never carries it (`ReleaseImageTests`,
`scripts/check-site-tokens.py` ▸ `check_release_images`). The
ruling is `docs/design-decisions.md` ▸ *A release carries at most
one image*.

**The release body has a form, and a parser enforces it (#873).**
The body OPENS with the image line, when the release has one,
then the sponsor paragraph — copied verbatim from
the previous release's body; it is a mechanism with no design
entry behind it, since it rules nothing about content beyond
what the license copy already does (copy states the license,
never a price) — then the curated `## Highlights` block, then
`--generate-notes`' list unedited. The paragraph reaches the release page alone: the
parser reads from `## Highlights`, and the site and Sparkle
render the parsed block, so it is never put in front of a user
who only asked to update; the curator's draft carries it so the
whole draft pastes as the body. Under `## Highlights`: a prose
summary of two or three sentences, optionally closing in one
`**Before you update:**` paragraph, then the typed `###` sections
`New`, `Improved`, `Fixed`, `Lua & CLI`, in that order, each
present only when it carries a bullet, one bullet per change
(#1542, held by `ChangelogParserTests` ▸ `malformedBodyRefused`;
a release before 2.0.0 keeps its free titles, and
`--body <file> --tag <tag>` checks one of those). A release MAY
open its sections with `### Spotlight` (#2038): rows — past
`SPOTLIGHT_ROW_GUIDELINE` of them, or a line past
`SPOTLIGHT_LINE_GUIDELINE`, `--body` warns and never refuses —
each `- **Title** — one line. {setting:<id>} {symbol:<sf name>}`,
both tokens optional, the summary then ONE intro sentence; a
`{setting:…}` names an id "Show me" can land on, listed
build-free in `scripts/spotlight-setting-ids.txt` and held to
the census by `SpotlightScriptParityTests` ▸
`landableListMatches`, and `--release` reads the TAG's own copy;
`changelog.yml` fetches that one tag before every publication
check — an unconditional shallow fetch, accepted over a lazy one
inside the script, which a body naming no setting would not need.
A patch's prose stays within `PATCH_PROSE_MAX_SENTENCES` and
`PATCH_PROSE_MAX_CHARS`. The list and the patch cap bind a
PUBLICATION read (`--body`, `--release`) and never `--all`,
which must not strip history of its block over a later rename
(`ChangelogParserTests` ▸ `malformedBodyRefused`,
`ChangelogSpotlightTests`); the rows reach the feed as the
optional `spotlight` key, no format bump
(`AppcastStructuredNotesTests`). Every reader of
the generated notes — the site, the feed, the update window —
branches on each section's generated `type` and never on its
displayed title, and a new type joins `changelog-sync`'s
`SECTION_TYPES` alone; a reader that keeps its own list of the
types (the window's Swift enum) is held to that table by a parity
test that runs the generator, never by a hand-typed copy
(`ChangelogEntryKeysTests`).
**Curate the draft,
then publish** — `release.yml` drafts, and
`.github/workflows/changelog.yml` fires on *publish* and syncs the
body onto the site's release-notes page AND into Sparkle's feed,
so publishing an uncurated body shows the raw generated list
until a correction lands — in the update window as well as on the
page, since both render the one curated block.
`scripts/release.sh` prints the skeleton after the tag push,
and `scripts/changelog-sync --body <file>` reads a DRAFT's body
from a file — the mode to use before publishing, since a
draft has no tag for `--release` to fetch. The same parser
refuses a body it cannot read rather than half-rendering it, and
`ChangelogParserTests` pins every refusal. `.claude/rules/site.md`
owns the generated file and the rest of that contract.

**Write the highlights for the installer, not for yourself.** A
release body is two tiers: a curated highlights block on top, and
beneath it the `--generate-notes` list the workflow already
creates, unedited, separated by an empty line. The highlights
name symptoms a reader would recognise rather than the mechanism
that produced them, carry no issue numbers (the generated list
below is the linked record), and stop at the few that are
genuinely news. The argument, the test to apply, and the worked
before/after that produced the rule are
`docs/design-decisions.md` ▸ *Release notes are written for the
person installing* — which also records why this one has no
guard.

**Nor is the ORDER a download channel opens in.**
`docs/design-decisions.md` ▸ *No distribution channel without an
update path* rules it — release page first, on a release cut to
be verified on a clean machine, and the site only afterwards —
and the person about to get it wrong is reading a release
procedure rather than a product decision, which is why it is
pointed at from here.

**Publishing is not this file's call.** The workflow drafts the
release rather than publishing it, and "No distribution channel
without an update path" in `docs/design-decisions.md` owns both
the reason and what a draft does and does not expose. Do not
change that step to publish without changing that entry first —
restating its argument here is how the two copies came to
disagree about a draft's reach on the day they were written.

**Homebrew advances itself; nothing here writes the cask.** The
cask lives in Homebrew/homebrew-cask and its autobump bumps it;
*Homebrew is the deliberate exception* in `docs/design-decisions.md`
owns why and what a stale cask costs. Never add a `no_autobump!` to
it, a workflow here that pushes to that repository, or a cask back
in `KiwiCanopy/homebrew-tap` (retired by KiwiCanopy/homebrew-tap#4).
A cask PR changing its `livecheck` keeps it reading a source only
publication advances — the latest release or the appcast — so a
draft never reaches Homebrew. `.github/workflows/homebrew-watch.yml`
only reads: it reds once the cask lags the latest release past the
grace in `scripts/check-homebrew-cask.py`, and it holds no write
credential (`HomebrewCaskWatchTests`).

**Advance the Nix flake only after publication (#2909).**
`.github/workflows/nix.yml` owns it: the `release.published` event
is the distribution boundary, never the tag push or draft
creation. It picks the release's one ZIP by name, verifies it
against GitHub's SHA-256 digest, and writes with a credential
scoped to `KiwiCanopy/nix` (`NIX_REPO_DEPLOY_KEY`). It rewrites only
`pkgs/kiwidesk/source.json`, through `scripts/update-nix-source.py`,
which refuses a downgrade and a new hash for a published version
(`NixSourceUpdateTests`). A manual dispatch is a retry of that same
published asset, not an alternate way to build or publish one.

**Advance the Claude Code plugin only after publication, and only
from `plugins/` (#2258).** `.github/workflows/claude-plugin.yml`
copies the PUBLISHED tag's `plugins/` folder — never `main`'s, and
a manual dispatch refuses a draft's tag — to
`KiwiCanopy/KiwiDesk-Claude` through that repository's own deploy
key, and stamps the release's version into the plugin manifest
there; the source keeps no version of its own
(`ClaudePluginSyncWorkflowTests`, `ClaudePluginSourceTests` ▸
`noVersionInSource`). KiwiDesk-Claude is an exact mirror, so a
change to the marketplace or the plugin is made in `plugins/` and
never in that repository. A new `kiwidesk mcp` tool owes the
plugin's skill a line (`ClaudePluginSourceTests` ▸
`skillNamesEveryTool`).

**Tell the looks gallery only after publication (#3892).**
`.github/workflows/looks-schema.yml` sends KiwiCanopy/KiwiDesk-Looks
a `kiwidesk-release` dispatch carrying the tag on
`release.published`, never on a tag push, and a manual run refuses
a draft's tag. That repository's sync runs `kiwidesk look-schema`
from the published app, so the event name and the
`client_payload[tag]` key are its contract, and a rename moves it
in step. A missing `LOOKS_DISPATCH_TOKEN` warns and passes, never
failing the release, since the gallery's weekly sync is the
backstop (`LooksSchemaDispatchWorkflowTests`).

**The server's verb and name are stored outside this repository.**
Every installed Claude Desktop extension bakes `kiwidesk mcp`'s
verb into its launcher, and the published plugin starts the
server by that verb under `MCPInvocation.serverName`, so renaming
either breaks installs nobody can reach. A rename is a crossing:
keep the old spelling answering, and ship the plugin's new
spelling in the same release (`MCPInvocationContractTests` pins the
stored spellings).

## Never `Bundle.module` in code that runs from the `.app` (#89)

Go through `ResourceBundle.locate` (`Bundle.kiwiDeskCore` /
`Bundle.kiwiDeskGui`).

SwiftPM's generated accessor searches `Bundle.main.bundleURL`,
which is the executable's directory for a bare binary but the
**bundle root** inside an `.app` — and codesign refuses to seal a
bundle with anything loose there ("unsealed contents present in
the bundle root", `Sealed Resources=none`). So the only location
that accessor accepts is one a distributable app cannot use, and
the resources live in `Contents/Resources` instead.

**The trap is that this cannot be caught on the machine that
built it.** The accessor's second candidate is an absolute path
into the `.build` directory that compiled it, so locally it
always resolves and any layout looks correct; elsewhere — or
after deleting `.build` — it matches neither candidate and calls
`fatalError`. A hard crash at first access, not a quiet fallback
to defaults. Verifying that the files are *present* in the bundle
proves nothing about this; only launching a copy with `.build`
moved aside does.

## Pruning build output (#3186)

**A script that deletes build output in a worktree (`.build`,
`site/node_modules`, `site/.astro`) calls `scripts/prune-builds`;
it never re-derives the predicate.** The script's header lists the
clauses that make a deletion safe — the gate held for the whole
sweep, no process using the tree, never the caller's tree, idle
build markers — and is their one home. A copy that dropped one
would delete a `.build` under a running compile or a launched
binary. It deletes only regenerable folders, never a worktree or a
branch.

**The idle clause takes the newest mtime over all of `.build`'s
children**, never named build files alone: a marker the toolchain
stops writing turns into "never built" on every lane (#3186).

**`scripts/gate-lock` prunes from inside its lock, before the
`exec`, on low disk, and a prune can neither fail nor hang the
gate** — `|| true`, and a timeout that stops the whole sweep's
process group before the gated command runs. The nested
`KIWIDESK_GATE_LOCK_HELD` path skips it. Both scripts find the
lock through `gate-lock --lock-path`, the lock file's one name.
`ExecTestsPruneBuilds` holds each clause and the trigger on
fixture worktrees with a lock of their own.

**The build tools' `TemporaryDirectory.*` leftovers in a temp dir
go through `scripts/prune-tmpdir`**, whose header is the one home
of its clauses. Every gate run calls it inside the lock on the
gated command's `$TMPDIR`, the dir its tests list at start. A
change to the clauses keeps the age guard, because other sessions
build beside the gate. The call is `|| true` under the script's
own `--timeout` alarm, so a failure never fails the gate and a
stall ends at the alarm (`ExecTestsPruneTmpdir` holds the clauses,
`ExecTestsPruneTmpdirGate` the call inside the lock and the alarm).

## Git hooks

`./scripts/install-hooks.sh` once per clone. The `pre-commit`
hook lints staged Swift, runs the locale checks when a catalog is
staged, and **refuses a commit made while HEAD is `main`** — the
exposure that actually bites is committing to `main` believing
HEAD is a feature branch, and the hook catches that before the
push does.

It predates server-side protection, which the free plan refused
for a private repo (`403 Upgrade to GitHub Pro or make this
repository public`) until the public flip let
`scripts/protect-main.sh` apply #487's ruleset. Both still earn
their keep: the ruleset is what red CI cannot get past, and the
hook is what tells you *before* you have written the commit.

Override a genuinely intended commit on `main` with
`KIWIDESK_ALLOW_MAIN_COMMIT=1`, which names the rule you are
skipping instead of `--no-verify` taking the lint and locale checks
with it.

**A script finds git's own files by asking git** (`rev-parse
--git-common-dir`, `--git-dir`, `--git-path`), never through
`$ROOT/.git`: in a worktree `.git` is a file, and most work here
runs in one (#4034). The hook links into the main checkout, so a
commit in any worktree runs the main checkout's `scripts/pre-commit`
whatever its branch (`ExecTestsInstallHooks`); its helpers come
from the committing worktree, through that hook's
`--show-toplevel` root.

## CI

`.github/workflows/ci.yml` builds, lints, and tests on pushes to
`main` and on PRs targeting it — and on the same two events for a
long-lived release branch, which is a merge target like `main`:
**a branch PRs merge into joins both trigger lists before its
first PR**, or those PRs merge with no CI at all. The macOS jobs are gated on a `changes`
job, so a change confined to `.github/ci-ignore.txt`'s list leaves
them skipped. A red build blocks merging. The release build runs
as a separate job (#532), required on `main` exactly like
`Build, Lint & Test` — `scripts/protect-main.sh`'s `CONTEXTS`
names both — and when to run it locally as well is decided by
the `verify-gate` skill, which owns that call.

**A macOS job carries `timeout-minutes`**, since GitHub's default
lets a hung one hold a runner for 6 h (`XcodePinParityTests` ▸
`everyJobHasATimeout`).

**Each test target compiles and runs in a job of its own, and a new
test target joins one of those jobs, in ci.yml and in release.yml,
in the same change**: `swift
test --test-product` builds that target and its dependencies, so the
two targets stop building and running in series
(`CiRequiredJobTests` ▸ `everyTargetHasAJob`,
`ReleaseTestPartitionParityTests` ▸ `productsAreTheTestTargets`).
The flag is hidden in SwiftPM (read 2026-11-06), so it may go
without notice; that fails the jobs loudly, and the remedy is one
test job running the plain `swift test`, with the judge's `needs`,
`CiRequiredJobTests`, release.yml's test jobs and
`ReleaseTestPartitionParityTests` moving in the same change. **The required context is the `build-lint-test` job, a
judge over the test jobs**, so moving a job costs no ruleset edit. It
fails closed: a job the filter's answer owed must have succeeded,
since a skip reaches it looking like a pass (`CiRequiredJobTests` ▸
`judgeFailsClosed`), and a gated job that is no required context of
its own joins its `needs` and its verdict (`CiRequiredJobTests` ▸
`judgeCoversEveryGatedJob`).

**Ratchet a compiler diagnostic on the DEBUG PR build, never on
the release job or the tag path (#1594).** `ci.yml`'s `Build`
step passes `-warnings-as-errors`, so a new warning reds a PR
someone is already reading; the release build and
`release.yml`'s test jobs take no ratchet, because a toolchain
bump that introduces a diagnostic would otherwise block a tag
push — a release refused over a deprecation notice. That is the
same asymmetry the rest of this section rests on: a PR is the
cheap place to fail, a release is not.

Two obligations fall out. **A diagnostic group held back is an
EXEMPTION and owes a liveness clause** — `DeprecatedDeclaration`
is downgraded only while the call it excuses still exists
(`AXHelper.swift`'s `activateIgnoringOtherApps`; `AXHelper.raise`
says what removing it takes, #496), and an exemption that outlives
its reason silently widens the hole it was cut for, the idiom
`CiPathFilterTests` ▸ `exemptionsAreLive` states. And **the ratchet itself is pinned
two-sided** — the debug step carries it, the release step must
not — since a one-sided clause passes on a workflow that
ratchets everything, which is the change this rule refuses.
`WarningRatchetWorkflowTests` holds all three for ci.yml, and
`ReleaseTestPartitionParityTests` ▸ `releaseTakesNoRatchet` the tag
path.

**The test steps pass the Build step's `-Xswiftc` arguments, the
same ones in the same order, so `Tests/` is ratcheted too
(#1596).** A difference is a test-only warning landing green, and
it rebuilds the package between the steps, since SwiftPM
recompiles when the flag set changes. `WarningRatchetWorkflowTests`
reads every test step's arguments — and the `verify-gate` skill's
local check — off the Build step's. What the ratchet does NOT
reach is worth stating once: `-Xswiftc` is swiftc's, so
`Vendor/`'s C stays clang's.

**A workflow runs other people's code only at a commit, with a
token it states (#4011).** Pin every `uses:` to the full commit SHA
with its `# vX.Y.Z` beside it, resolved from the action's own
repository; a tag can be moved by whoever holds that repository, and
Dependabot bumps the pair. Give each workflow or each of its jobs a
`permissions:` block. A checkout sets `persist-credentials: false`
unless a later step pushes, and then it names the `token:` or
`ssh-key:` it pushes with. `WorkflowSupplyChainTests` holds the
shapes; that a SHA is the version its comment names, and that a
checkout keeping a credential really pushes, is review's.

**Every macOS job resolves through `scripts/resolve-packages`,
right after `Select Xcode` and before any step that would resolve
on its own (#3591).** A fresh VM clones every dependency, and
github.com sometimes refuses an anonymous clone; the script
retries once after clearing the clones (the user-global cache
only under `CI=true`), and resolves only from
`Package.resolved`, so a stale or broken pin still fails both
attempts. A new macOS job takes the step, and no job spells the
resolve or the retry itself (`ResolvePackagesWiringTests`;
`ResolvePackagesTests` holds the retry).

**Every ratcheted step runs through `scripts/warning-gate`
(#1780).** `-warnings-as-errors` cannot promote an isolation a
type inherits from an SDK class (`NSView`): it stays a warning
and lands green. The gate fails on any `.swift` warning left in
the output outside the groups the wrapped command itself
downgrades with `-Wwarning`, so the exemption is never a second
list. It matches only after cutting SwiftPM's `[N / M]` progress
marker, which rejoins a diagnostic the marker split (#3299); the
cut takes the marker and its newline, never joining a line onto a
diagnostic's head
(`WarningGateTests` ▸ `lookAlikeMarkerKeepsItsWarning`).
`WarningGateTests` holds the behaviour and the wiring, and
the release step refuses the gate as it refuses the flag
(`WarningRatchetWorkflowTests` ▸ `releaseStepIsExempt`).

**`ci.yml` filters by exclusion; `site.yml` filters by
inclusion.** Keep it that way. The site build's inputs are a
closed, small set, so naming them is safe. The app's are open, and
an include list there fails *open* — add a directory, forget to
map it, and its suites stop running while CI stays green.
Excluding is the failure this repo can afford: a missing entry
costs runner minutes, not correctness. Those minutes are the
reason the filter exists at all, macOS runners billing at a 10x
multiplier against the free allowance while the repo is private.

**Gate the expensive jobs, never the trigger.** A workflow filtered
out by `paths-ignore` never reports a check run at all — not
skipped-as-success, absent — so a required status check waits
forever on it. A job skipped by `if:` satisfies one. Both shapes
save the same macOS minutes; only the second survives
`scripts/protect-main.sh` (#487). `ci.yml` therefore always
triggers, and a cheap `ubuntu-latest` `changes` job reads
`.github/ci-ignore.txt` and gates the macOS jobs on its
output — and on its failure too: a gated job's `if:` takes
`!cancelled()` and a failure arm, so a `changes` job that did not
succeed runs everything. The bare `if:` implies `success()`, and a
failed filter would otherwise skip the build and pass the check
with nothing run (#1984, `CiPathFilterTests`). `site.yml`'s
`pull_request` trigger takes the same shape, since `Build site` is
required too; `.claude/rules/site.md` owns it.

**Add an entry to `.github/ci-ignore.txt` only when no test, no
build step and no lint step reads the path** — and audit all three,
not just the first. `CiPathFilterTests` holds the line, checks the
workflow still consults the list and still gates on it, and states
in its own doc comment what it cannot see. Read that before adding
an entry; a deep multi-component path earns much weaker cover than
a whole top-level directory.

**A change confined to `.claude/` and `AGENTS.md` takes the
instruction lane (#2712)**: lint and the suites that read those
paths, never the whole suite or the release build. They cannot join
the ignore list, since tests read them. The `changes` job picks the
lane for a pull request, or a dispatch standing in for one
(`filter_paths`) — `main`'s push run stays the full-suite
backstop, since the lane never passes a tree in full — any other
path clears it, and its job gates on the
filter having succeeded, so a filter that failed runs
everything. The
suites run are `.github/ci-instruction-readers.txt`, held to the
tree both ways by `CiInstructionLaneTests`: a suite that starts
reading `.claude/` or `AGENTS.md` joins that list in the same
change, and a reader the suite's literal scan cannot see — a path
assembled from other components, or one a spawned script reads —
is review's.

**The one whole-CI skip a pull request gets beside the list is the
release's own two PRs, and `scripts/ci-release-only` is the one place that says yes**
(#2106, #4105): the version stamp, on a `chore/stamp-*` branch, and
the sweep `changelog.yml` opens, on a `chore/changelog-*` branch. Its
header owns the clauses and names what gates each tree instead, so a
change that moves one of those owes the skip a fresh look. On a tree
match the tag's test jobs are the first full suite run a stamp's cut
waits for, which is why the tag tests itself. While the sweep skips,
**`Build site` must stay a required check on `main`, and main's push
CI must keep running the full suite on the sweep's merge**, which no
pull request passed in full; a merge that fires no push (the
`github.token` fallback) owes `main` a dispatch of `ci.yml`.

The `changes` job runs the script from the BASE commit and only
for this repository's own branches, so neither a PR nor a fork
judges itself. Whatever a verdict reads — the ignore list, the
sweep's parser, the marker's spelling — comes from the base too, and
every unknown answers no. A new skip clause joins that script
rather than a second exception beside it (`CiStampOnlyTests`,
`CiReleaseSweepTests`).

**A push to `main` skips a tree its own pull request passed in full
(#4012).** `scripts/ci-passed --by-pull-request` owns what that
takes, run from the commit before the push, and anything but a yes
runs everything. Two things keep a yes honest, so never loosen
either: it reads the three suite jobs of that one pull request,
which no partial run can fake, and it needs the run's own mark that
the tree it tested was the head's, since a pull request tests a
merge with whatever its base was then. A dispatch never skips: it is
the remedy `ci-passed` prints (`CiTreeTestedTests`,
`CiTreeTestedWorkflowTests`).

**A workflow that changes the tree opens a PR; it never writes to
`main`.** `.github/workflows/app-font.yml` watches the vendored
SketchyBar App Font weekly and is the shape to copy for any later
**watcher** — something that polls an upstream nobody here
controls. The Sparkle appcast is deliberately NOT one: it is
generated from this repo's own published releases, on the
`release: published` event, so it lives beside the notes it
shares a corpus with in `changelog.yml` rather than in a poller
of its own. What it does inherit is this rule's first clause —
run the gate before the PR exists, because a PR opened with
`GITHUB_TOKEN` fires no workflows, so `changelog.yml` runs the
site build AND `check-site-tokens.py` itself. Three obligations, all
enforced by `AppFontWorkflowTests`: it **calls the developer
script** rather than re-implementing the vendoring inline, because
only the hand-run path is ever exercised outside the cron; it
**gates the macOS job on a cheap `ubuntu-latest` check**, the same
trade `ci.yml` makes; and it **opens its PR with the sync PAT and,
only on the `GITHUB_TOKEN` fallback, runs the gate before the PR
exists**. The PAT (`RELEASE_SYNC_TOKEN`, the token below) fires
`pull_request`, so `ci.yml` and `cla.yml` report on the PR with no
"Approve and run" and `ci.yml` is the gate; a PR opened with
`GITHUB_TOKEN` fires nothing, so there the workflow run log is the
only proof the drop was ever built. The PAT reaches the PR step
alone — the checkout persists no credential, so the vendoring
script and the build never hold it.

**A fourth: the app-font PR states whether it needs the owner's
look, and that verdict is computed per app name.** The bar reaches
a ligature only through `AppFontGlyphMap.ligature(for:)`, so
`scripts/app-font-diff` resolves every name both drops can tell
apart the same way — exact first, then the longest `*` prefix — and
compares the glyph each draws through the font's `liga` lookup. A
drop in which every app draws the identical glyph is labelled
`app-font: additions only` and may land on green; any other lists
exactly the apps whose glyph moved. Only an explicit `false`
labels, and a failed diff opens the PR saying so, unlabelled. The
diff step holds `github.token` alone and pins fontTools
(`AppFontDiffWorkflowTests`). A change to the name resolution moves
`AppFontGlyphMap` and the script together, and
`AppFontDiffScriptTests` holds the two equal and the verdict on
the shapes that would pass as additions; the `APPM` schema moves
the decoder, `update-app-font.sh`'s sanity check and the script
together.

**A workflow-opened PR gets its CI started for it, and one it
expects to merge itself gets armed too.** Running the gate before
the PR exists proves the change; it does not get the PR merged.
Branch protection requires the contexts `scripts/protect-main.sh`
lists, and a PR opened with `GITHUB_TOKEN`
fires no `pull_request`, so none of them ever reports and the PR
sits BLOCKED — the release path hit that
at v1.1.1, and every release before #1154 needed a human between
publishing and the feed going live. So the workflow starts
`ci.yml` itself, through `workflow_dispatch`, which is the one
event a `GITHUB_TOKEN` may still create (observed 2026-08-31
against this repo), and arms auto-merge beside it.

**That fixed one gate of three, and the other two are what a
release actually strands on.** v1.1.2's #1191 cleared the
dispatch and stranded anyway: two further suites sat
`action_required` with zero runs — GitHub's "Approve and run"
gate, applied to the bot's own PR — and once approved, the
auto-merge the bot had armed was never taken by the merge
queue `main` carried at the time, which took the same PR
immediately when a person enqueued it. Both are the
actions-can't-trigger-actions family
one step further along, and neither is reachable from a
workflow file.

**So the token is the fix, and the job threads ONE of it**
(`SYNC_TOKEN`, read by the checkout that pushes, by every `gh`
step, and so by the PR and the arming alike). A real actor's
token fires `pull_request` normally, is not held for approval,
and arms an auto-merge GitHub honours. It **falls back** to
`github.token`, because a repository without the secret must
still open the PR it opens today — and on that path the
dispatch is what makes the PR reportable, so the dispatch
**stands down when the token is the PAT**: left unconditional it
would put two suites reporting the same required contexts on
one head, a race over which verdict lands. **The fallback
delivers less since the CLA check (#1521):** a `github.token` PR
fires no `pull_request_target` either, and `cla.yml` cannot be
dispatched — the action needs a PR event — so on that path the
sync PR sits blocked on "CLA" and "Build site" until a human pushes
any commit to its branch, the remedy `app-font.yml`'s fallback PR still states.
On the PAT path "CLA" passes: the PR's author is the owner, signed
once, and the `github-actions[bot]` commit author is on the
allowlist. The sync PR also waits on `Build site` there, whose
checks reach further than the workflow's own pre-PR build, and that
is ruled: a red holds the feed back rather than shipping past the
gate, so **a red on the sync PR is a release problem to read, not a
check to wait out**.

**The dispatch and the arming are owed to a PR nobody is
watching land, and that is the scope.** The release path is unwatched by
construction — publish, and the feed waits on the sync PR — so
it owes both. `app-font.yml`'s PR is the other shape: the
orchestrator lands it, and the workflow never merges it or arms a
merge; with the PAT its CI starts on the PR's own event, and
only its fallback leaves the start to its reviewer. That is a
scope line, not an argument that it is fine: the two halves are
separable, and a workflow-opened PR that acquires an unwatched landing owes
the dispatch on the day it does.

**The dispatch is filtered, and that buys the PR leg only.** It
passes `filter_paths`, asking that run to apply
`.github/ci-ignore.txt` the way the `pull_request` it stands in
for would — so a `site/**`-only sync reports both contexts in under
a minute instead of paying a full macOS build
before it can land. (The `merge_group` leg went with the queue
on 2026-09-14; `main` requires an up-to-date branch instead, so
the PR run IS the run on the merged result.) The dispatch applies
that list alone, never `scripts/ci-release-only`, so a sweep holding
docs pages runs everything there. The button's
default stays OFF for a
different reason again — it is the manual override for a WRONG
entry on that list (#661), and an override that re-read the list
would be no override.

`ReleaseSyncTriggerTests` holds the dispatch and the arming and
`ReleaseSyncTokenTests` the token, each scoped through
`workflowSource`/`workflowStep` rather than a reader of its own,
and reads every input name off the dispatching side to require
it of the accepting one. That parity is worth having even though
a one-sided rename is not silent: the dispatch API refuses an
undeclared input outright (`422 Unexpected inputs provided`,
observed 2026-08-31), so the failure lands on the release run —
after publishing, with the feed waiting — and the guard moves it
to PR time. It states in its own doc comment what it cannot see:
whether GitHub takes an auto-merge a bot armed is answered only
by a real release.

**A path a rule file pins is a path the suite reads.**
`InstructionPinTests` resolves every `paths:` entry in
`.claude/rules/*.md`, glob or literal, so ignoring one makes its
rename a CI-skipping change that reds `main` afterwards. `docs/**` looked
like the safest entry on the list for exactly the wrong reason —
no test opens a docs page, but `localization.md` pins two — and it
reached review before the guard grew a check for it.
