---
paths:
  - "site/**"
  # The Node version would be restated here, not in site/.
  - ".github/workflows/site.yml"
  - ".github/workflows/site-daily.yml"
  # The scripts this family constrains hardest — the published
  # body as an input contract, the appcast written from released
  # bytes, the release-time retirement of the docs markers. They
  # live in scripts/, so nothing under site/** loads for whoever
  # edits them.
  - "scripts/changelog-sync"
  - "scripts/appcast-sync"
  - "scripts/unreleased-strip"
  - "scripts/check-site-tokens.py"
---

# Marketing / docs site (`site/`)

Canonical for this subsystem (AGENTS.md §3 and §5 index it). This
file holds the rules that bind every site edit and the index of its
siblings below.

## Which file owns this door

Read the sibling before you add or change a door of its kind. A
sibling loads only for a file its `paths:` match. A new file may
match none, or only some of those that bind it, and so may an
existing file that starts doing what a sibling governs. Find every
row its doors fall under, and add the file to each sibling's
`paths:` that misses it in the same change, as a glob: a
literal path under `site/` reds `CiPathFilterTests`.

| File | Read it before you touch |
|---|---|
| [docs-pipeline](site-docs-pipeline.md) | a remark plugin, the Markdown processor, a local rebuild that checks one, or the built docs pages' links and headings |
| [unreleased](site-unreleased.md) | the `:::unreleased` marker: its grammar, the release sweep, the badge |
| [brand](site-brand.md) | a color: the token layer, contrast, the browser-chrome metas |
| [hosting](site-hosting.md) | Pages config, an input the build reads from outside `site/`, the daily deploy hook |
| [build-reads](site-build-reads.md) | a value fetched while the site builds: stars, voices, the looks gallery and its look format; a voice's withdrawal |
| [pages](site-pages.md) | an inline script, a page's language, a template comment, a string in a site catalog |
| [routes](site-routes.md) | the 404, a new locale, a sitemap path, a route an installed app links |
| [changelog](site-changelog.md) | `changelog.json`, what a release body may say, a release's image |
| [downloads](site-downloads.md) | a download button or a sentence that names a download |
| [feeds](site-feeds.md) | `appcast.xml`, `roadmap.json`, `llms.txt`, any path a program reads, or the docs sidebar's groups |
| [gate](site-gate.md) | a check on built pages, `site.yml`'s input list, the required check |

## `docs/` reaches the site through a symlink

Doc *content* edits flow to the site automatically — **never
hand-copy a doc into `site/`**. The symlink is not full coverage
though:

- a **new doc page** needs a sidebar entry in
  `site/astro.config.mjs`;
- **site-only surfaces** (the landing page, cross-page callouts)
  are updated in the same change set when a feature warrants
  surfacing there — e.g. a new layout mode (#128) adds its
  user-guide / reference prose *and* whatever nav or callout makes
  it findable.
- `site/src/assets/brand` is a symlink to the repo's `assets/`.
- Site i18n is hand-maintained (not generated from the app
  catalogs).

## Build

Run `npm run build` in `site/` when you touch either, after
`nvm use` there. **`site/.nvmrc` is the one copy of the Node
version** — read by that command and by CI's `node-version-file`,
so never restate the number in prose or in `site.yml`.

Astro refuses anything below 22.12, and an install performed on an
older Node resolves the wrong platform binaries, so a later
`nvm use` alone still fails on a missing native binding — delete
`node_modules` and reinstall if that happens.

**Never add a second Node pin file.** Cloudflare Pages resolved
`.node-version` ahead of `.nvmrc` as of 2026-07-30, so a duplicate
does not merely restate the number — it *wins* the deploy, while
every local and CI signal keeps reading `.nvmrc`. What is silent is
which pin wins; the outcome is a loud engine error, on the one
machine you are not watching. This repo carried a stale
`.node-version` below Astro's floor against a current `.nvmrc`
until #106. `package.json` → `engines` is not a safe alternative
either: Cloudflare's own docs listed it as unsupported by the
Pages v3 build image (2026-07-30).
