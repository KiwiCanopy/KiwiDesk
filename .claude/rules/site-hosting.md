---
paths:
  - "site/wrangler*"
  - "site/astro.config*"
  - "site/src/lib/roadmap*"
  - "site/src/pages/roadmap*"
  - ".github/workflows/site-daily.yml"
  - ".github/workflows/site.yml"
---

# Cloudflare Pages

Part of [site.md](site.md), which holds the
family's shared rules and its index.

## Cloudflare Pages: the dashboard is not a config surface (#106)

`site/wrangler.toml` is committed, and its presence makes Pages
source project config from the file and **ignore environment
variables added in the dashboard** — a `SITE_URL` set there never
reaches a build (observed on the KiwiCanopy launch, 2026-07-29).

So configure the site in the repo, not the dashboard: the
canonical URL is the committed default in `astro.config.mjs` and
`SITE_URL` is a local override for one-off builds only. That
wrangler.toml holds the one-time setup fields too, including the
one that reads wrong — *Build output directory* is relative to
*Root directory*, so it is `dist`, never `site/dist`.

### Build watch paths are the one field the repo cannot hold

`wrangler.toml` has no key for **Build watch paths**, so that
single field is dashboard-held by necessity rather than by
preference (Workers & Pages ▸ `kiwidesk` ▸ Settings ▸ Build).
It must cover `site/*` and every input the build reads from
outside `site/`, and should cover nothing more, so a PR that
touches none of them starts no deploy — which is also what stops
the Pages bot commenting on every Swift-only PR, and with it the
mail GitHub sends the author about that comment.

Nothing in this repo can read that field, so the two obligations
below are the whole of its enforcement:

- **A change that gives the site build an input outside `site/`
  asks the owner to widen the watch path before it merges.** Find
  the current ones with `git ls-files -s site | grep ^120000` (the
  symlinks) and the build files that read `..` paths
  (`src/pages/roadmap.json.ts` reads `ROADMAP.md`, #1813). Miss
  one and the include list is silently wrong: the symptom is a
  *stale production site* — no build runs, so no build can go red,
  and the daily rebuild below only bounds the staleness to a day.
- **Write the include as `site/*`, never `site/**`.**
  Cloudflare's wildcard matches path separators, so `site/*`
  already covers `site/src/pages/index.astro` (their own example:
  `docs/*` matches `docs/guides/advanced/config.md`). `**` is
  undocumented there, and a pattern that matches nothing skips
  every build, production included.

Excludes are evaluated before includes, so an exclude added later
cannot be reasoned about from the include line alone.

### The daily deploy hook is a credential, not a setting (#1659)

`.github/workflows/site-daily.yml` rebuilds the site once a day
by POSTing to a Pages deploy hook, so values read at build time —
the star count, the voices — stay fresh on days nothing merges.
Cloudflare mints hooks only in the dashboard, and the URL is a
credential: **keep it in the `CF_PAGES_DEPLOY_HOOK` secret, never
in a committed file.** A rotated hook moves the secret in the same
sitting, and the workflow must red without the secret rather than
skip, so a missing one is seen instead of a count that quietly
freezes.
