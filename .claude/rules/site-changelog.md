---
paths:
  - "scripts/changelog-sync"
  - ".github/workflows/changelog.yml"
  - "site/src/data/**"
  - "site/src/lib/changelog*"
  - "site/src/lib/release-image*"
  - "site/src/components/Changelog*"
  - "site/test-changelog*"
  - "site/public/releases/**"
---

# The generated changelog

Part of [site.md](site.md), which holds the
family's shared rules and its index.

## `src/data/` is generated (#873)

**`site/src/data/changelog.json` is written by
`scripts/changelog-sync`, never by hand.** It is rebuilt from the
published GitHub release bodies on every `release: published`, so
a hand edit survives exactly until the next release and then
disappears with no diff to explain it — the same trap the app
locale catalogs carry, one shelf over. Change what a release body
says, or change the generator; the file itself is output.

**The published body is an input contract, and the parser is what
holds it.** `scripts/changelog-sync --release <tag>` refuses a
body with no `## Highlights` block, no summary sentence, an empty
section or entry, a heading outside `##`/`###`, a nested list, a
code fence, a second `## Highlights`, or an issue number in ANY
authored slot — the entries, the summary and the section titles
alike — and names every problem at once rather than the first. A
template is a suggestion that drifts on the release someone is in
a hurry for; refusing is what keeps the shape identical across
releases, and it fails the workflow loudly instead of rendering a
half-page. From 2.0.0 it also holds the typed grammar
`packaging-and-release-release-notes.md` states — a title outside
the four types, a type repeated or out of order, prose under a
type, and a Before you update paragraph that is misplaced,
repeated or empty. Each of those refusals is pinned by
`ChangelogParserTests`, which also pins the bodies that must NOT
be refused — a guard that rejects legitimate input gets switched
off.

**Check a draft before publishing it**, with
`scripts/changelog-sync --body <file>`: a draft has no tag, so
`--release` cannot see one, and publishing is what puts the body
on the site. `scripts/release.sh` prints the skeleton after the
tag push, which is the one place every release passes through.

The section titles are the typed grammar's from 2.0.0 (#1542);
a release before it keeps the free titles it was published with.
The page branches on each section's generated `type`, never on
its title. `site/test-changelog.mjs` holds the view over fixtures,
since the corpus has no typed release before 2.0.0, and
`check-site-tokens.py` ▸ `check_typed_changelog` holds the built
render once one exists. What the
entries must SAY is `docs/design-decisions.md` ▸ *Release notes
are written for the person installing*, which is a review-time
rule by its own ruling and has no guard.

**A release's `image` is a route under `public/releases/`, read
off the tree by `changelog-sync`, never typed into the data.**
The page sizes it from the file's own PNG header
(`src/lib/release-image.ts`), so the build fails on a route
whose file is gone rather than shipping a broken picture, and
`scripts/check-site-tokens.py` ▸ `check_release_images` holds the
built pages to drawing it and the feed to carrying none.
