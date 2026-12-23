---
paths:
  - "site/src/styles/**"
  - "site/src/components/**"
  - "site/gen-poster*"
  - "scripts/check-site-tokens.py"
---

# Brand colors

Part of [site.md](site.md), which holds the
family's shared rules and its index.

## One brand-color layer, imported by both stylesheets

`site/src/styles/brand-tokens.css` is the **only** place a brand
hex may be written. `theme.css` (the Starlight docs, wired through
`customCss` in `astro.config.mjs`) and `landing.css` (every
non-Starlight surface — landing, guide, legal) must both `@import`
it and map their own role names through `var()`.

Neither may re-state a brand hex. The two reach **disjoint page
sets**, so nothing renders both at once and nothing makes them
agree on its own: they had each declared the same nine hexes
independently, several under divergent names for one color
(`--kiwi-green` vs `--kiwi-flesh`) — the vocabulary split
[config-vocabulary.md](config-vocabulary.md) exists to prevent,
one layer below Swift. When two names compete for one color, keep
the one with live `var()` consumers.

**The light-mode text green is derived, not chosen.** Raw
`--kiwi-flesh` is ~2.3:1 on the light surfaces and fails AA, so
every light text/link/eyebrow role takes `--kiwi-flesh-text`, the
50/50 midpoint of `--kiwi-flesh` and `--kiwi-ink` shared with the
wider brand family (#635). Never put raw `--kiwi-flesh` on text.

An edit to `--kiwi-flesh` or `--kiwi-ink` must include a manual
cross-repo check against kiwicanopy.com and KiwiCV. The local guard
can enforce the relationship but cannot see those repositories.

`scripts/check-site-tokens.py` enforces all of the above: it
rejects a brand hex written anywhere else under `site/src`,
recomputes both the midpoint and the WCAG contrast from the tokens
rather than restating them, and fails if a stylesheet drops the
import. The site workflow runs it against the built artifact.

Two gaps it deliberately leaves:

- **Alpha variants.** `landing.css` still spells brand colors as
  decimal `rgba()` triples wherever it needs opacity —
  `rgba(141, 179, 84, 0.45)` is `--kiwi-flesh`. Folding those in
  wants relative-color syntax (`rgb(from var(--kiwi-flesh) r g b /
  0.45)`) and its own browser-support call; until then, don't add
  new ones by hand.
- **Values CSS cannot reach.** A `<meta name="theme-color">`
  attribute cannot read a custom property, so the shared
  `ThemeHead.astro` component owns those non-token browser-chrome
  colors for every standalone page, one per theme, and keeps the
  metas on the resolved `data-theme` rather than on the OS alone.
