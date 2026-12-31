---
paths:
  - "scripts/check-release-keys"
  - "scripts/build-app.sh"
  - "scripts/appcast-sync"
  - ".github/workflows/release.yml"
  - ".github/workflows/changelog.yml"
  - ".github/workflows/nix.yml"
  - "scripts/sparkle-public-key.js"
  - "Sources/KiwiDesk/Updates/ReleaseNotes*.swift"
  - "Sources/KiwiDesk/Updates/UpdateNotes*.swift"
  - "Sources/KiwiDesk/Updates/WhatsNewFeed*.swift"
---

# Packaging: the Sparkle feed, its keys and signature

Part of [packaging-and-release.md](packaging-and-release.md),
which holds the family's shared rules and its index.

## The Sparkle feed, its keys and its signature

**`SUFeedURL` and `SUPublicEDKey` are permanent from the first build
that ships them.** An installed copy looks at no other feed and trusts
no other key, so changing either reaches nobody who has not already
updated — and losing the EdDSA private half strands every installed copy
with no recovery. It belongs wherever the Developer ID certificate
belongs, and in the `release` environment's `SPARKLE_PRIVATE_KEY`; the
repository secret of that name goes when
[packaging-and-release-release-cut.md](packaging-and-release-release-cut.md)
says. **Leave `SUEnableAutomaticChecks` set.**
`docs/design-decisions.md` ▸ *Background update checks are on, and there
is no switch* is the ruling, and unsetting the key is what changes it.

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
`.claude/rules/site-feeds.md` owns the generated file itself.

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
