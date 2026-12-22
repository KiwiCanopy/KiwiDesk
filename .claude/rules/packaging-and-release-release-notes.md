---
paths:
  - "scripts/changelog-sync"
  - ".github/workflows/changelog.yml"
  - "scripts/spotlight-setting-ids.txt"
  - "Sources/KiwiDesk/Updates/UpdateNotes*.swift"
  - ".github/workflows/release.yml"
  - "scripts/release.sh"
---

# Packaging: the release body and its highlights

Part of [packaging-and-release.md](packaging-and-release.md),
which holds the family's shared rules and its index.

## The release body, its highlights and the draft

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
`ChangelogParserTests` pins every refusal. `.claude/rules/site-changelog.md`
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
