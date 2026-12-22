---
paths:
  - "site/src/pages/**"
  - "site/src/lib/locales*"
  - "site/astro.config*"
  - "Sources/KiwiDesk/SupportLinks.swift"
---

# The 404, the sitemap and the routes the app links

Part of [site.md](site.md), which holds the
family's shared rules and its index.

## The 404 is a user page, so withdraw Starlight's (#635)

`src/pages/404.astro` and `disable404Route: true` in
`astro.config.mjs` move together, and **both** one-sided states
build green:

- **Page, no flag.** A user page already outranks Starlight's
  injected route, so the override works — while Astro logs a
  duplicate-route collision it says "will result in a hard error in
  following versions" (astro 7.1.1 / starlight 0.41.3, 2026-07-30).
  A log line fails no build, so the site ships until a bump.
- **Flag, no page.** Starlight injects its stock route only when
  the option is false, so withdrawing it with nothing in its place
  emits **no `404.html` at all** and the host serves its own
  generic one forever.

`scripts/check-site-tokens.py` therefore asserts on the *artifact*
— `dist/404.html` exists and carries a marker only the branded page
emits. That also covers a rename of the page and an upstream rename
of the option, neither of which a config-pair check would see.

Static hosting serves that one page for **every** unmatched path,
including `/de/*` and `/ja/*`, so it cannot pick a locale from the
URL: every locale renders on it together. Which is also why it must
not carry `Landing.astro`'s language-resolve script — that
redirects a stored-locale visitor to `/de/` or `/ja/`, which on a
404 URL swallows the broken link and lands them on a homepage with
nothing to explain why.

Consequence for **adding a locale**: `404.astro`'s `alts` array is
one of a dozen places in `site/src` that hand-enumerate the locale
set, so a new locale must be added there or its 404 omits itself.
`docs/translating.md`'s add-a-locale section owns the full list and
gives a grep for finding them rather than an enumeration to keep in
step.

## The sitemap's paths, and the routes the app links

**A path joins `sitemap.xml.ts`'s `paths` only once its `/de/` and
`/ja/` routes exist.** Every entry there is emitted for all three
locales with `hreflang` alternates, so a single-locale route
advertises two URLs that 404.

**The app links `/guide/` and `/looks/`, so those routes are not
the site's alone to move (#1019, #1740).** `SupportLinks.guideRoutes`
and `SupportLinks.looksRoutes` name the locales KiwiDesk sends a
reader to in their own language, one set per page, and an
installed copy links whatever it was built with — so dropping or
renaming `/de/guide/` or `/de/looks/` strands that link instead of
breaking a build. Narrow the Swift list in the same change set,
never the route alone; a page the app starts linking gains its own
set and joins the check's list. `scripts/check-site-tokens.py` ▸
`check_guide_routes` holds them against the BUILT pages, on the
site gate for the reason the feed check is
([site-gate.md](site-gate.md)), and reads those Swift
lists rather than restating them; `site.yml` takes
`SupportLinks.swift` as a path input so the check fires when
either side moves. It holds the HOST beside the routes, against
the `site` value `astro.config.mjs` publishes — a domain change
moves every route at once, and it is the appcast's permanence
([site-feeds.md](site-feeds.md)) reached through a different door. One-directional on purpose: a
locale the site GAINS does not red, the app keeping that reader
on a live English page until someone widens the list.
