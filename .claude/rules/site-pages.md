---
paths:
  - "site/src/components/**"
  - "site/src/pages/**"
  - "site/src/i18n/**"
  - "site/csp-inline-scripts*"
  - "site/public/_headers*"
  - "site/astro.config*"
---

# Page scripts, language, comments and catalogs

Part of [site.md](site.md), which holds the
family's shared rules and its index.

## An inline script runs by hash (#3021)

`site/csp-inline-scripts.mjs` gives every built page a `<meta>`
`script-src` listing its inline scripts by hash, and
`scripts/check-site-tokens.py` ▸ `check_inline_scripts_hashed` holds
the built pages to it. `_headers` keeps `'unsafe-inline'` because it is one policy
for every page; browsers enforce both.

- **Never add an `on*` attribute.** A hash cannot allow one, so it dies
  with only a console error. Use `addEventListener`.
- **Never set `'unsafe-inline'` on the page policy to get a script
  working.** A script the build emits is hashed already; one that fails
  was added after the build or at runtime, and that is the thing to fix.
- **Never turn on `security.csp` or `ClientRouter` without redoing this.**
  `security.csp` skips `is:inline` scripts and puts hashes in `style-src`,
  which makes browsers ignore the `'unsafe-inline'` that Mermaid's injected
  `<style>` needs (astro 7.4, 2026-11-05). `ClientRouter` runs the next
  page's scripts under the first page's policy and blocks them, and no
  check on built pages can see that.

## Only the bare root looks for a language

On every other URL the path decides. Never redirect another page by
`navigator.language` or the stored `kiwidesk-site-lang`, and keep
`/` English for a click from kiwicanopy.com or from this site:
English lives only at the unprefixed URL, so a link has no other
way to ask for it.

## Template comments ship to visitors (#557)

An `.astro` **template** comment written `<!-- ... -->` is emitted
verbatim into `dist/` and downloaded by everyone; only JSX-style
`{/* ... */}` is stripped at build.

The design rationale in `site/src/**` — the notes citing AGENTS.md
sections, issue numbers and `docs/` paths that explain a
non-obvious UX call, e.g. why there is deliberately no App Store
badge — is worth keeping in the source and must use `{/* */}`.
`Guide.astro` and `Landing.astro` published ~22 KB of it across
the locales before #557.

Two places are **not** template: frontmatter (between the `---`
fences) is already JS, so leave it alone; and inside
`<script is:inline>` / `<style>` Astro treats the body as raw
text, where a JSX comment renders literally — use `//` there.

A comment body containing `*/` self-terminates early, so check
before a bulk swap. Verify one by rebuilding the pre-change
baseline, regex-stripping `<!--.*?-->` from its output and diffing
against the new build: byte-identical across every page proves no
markup was swallowed by a mis-terminated delimiter, which counting
`<section` only weakly suggests.

## Site catalog parity (#869)

**Every site catalog carries every key `en.json` has**, enforced
by `scripts/extract-keys --site --check`, which `site.yml` runs on
any PR touching an input on its list. The app
corpus deliberately has no such rule: an `L(key, english)` call
site carries its English inline, so an app locale may lag and the
worksheet round exists for it to catch up. A site component reads
`t.<key>` and an absent key renders **nothing**, so the same
laxity is a blank on a published page in a language the reviewer
may not read. Clear a failure with `scripts/extract-keys --site
<locale>` and `scripts/merge-keys --site <locale>` — never by
deleting the English key.
