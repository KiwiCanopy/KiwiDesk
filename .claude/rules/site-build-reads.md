---
paths:
  - "site/src/lib/stars*"
  - "site/src/lib/voices*"
  - "site/src/lib/looks*"
  - "site/src/components/Look*"
  - "site/src/components/Landing*"
  - "site/astro.config*"
---

# Values read while the site builds

Part of [site.md](site.md), which holds the
family's shared rules and its index.

## Build-time reads (#1659, #2369)

A value the site takes from outside the repo is read while it
builds and never from a visitor's browser, which the CSP and the
privacy policy promise — the star count (`src/lib/stars.ts`), the
voices (`src/lib/voices.ts`, Sanity) and the looks gallery
(`src/lib/looks.ts`, the KiwiDesk-Looks repository's `index.json`,
#1740; watched by `check-site-tokens.py` ▸ `check_looks_rendered`)
are such reads. **Every such read obeys four rules:**

- **No secret.** Pages passes none to a build
  ([site-hosting.md](site-hosting.md)), so the read
  is unauthenticated against a public source, its id committed.
- **A timeout and a fallback that never fails the deploy.** A
  deploy that breaks on someone else's outage also holds back the
  next voice withdrawal. Stars fall back to a reached count; the
  voices to no section, and a photo the CDN does not serve to the
  monogram — never a committed snapshot, which would put the
  personal data back in this repo.
- **A fallback that is silent on Pages is watched on the site
  gate.** `check-site-tokens.py` ▸ `check_voices_rendered` reds
  when a landing page draws no voice, so a dataset turned private
  or a field renamed in the Studio reds a PR instead of quietly
  emptying production. Name the watcher at the read.
- **Remote media reaches `dist/` through astro:assets.**
  `check-site-tokens.py` ▸ `check_no_sanity_in_dist` reds on any
  `<img>` source on another host and on any Sanity host in a built
  file.

None of these is a path, so the build watch paths
([site-hosting.md](site-hosting.md)) do not
change for them.

**A withdrawn voice leaves the live site at the next build**: the
daily hook bounds it to a day. To make it immediate, add a Sanity
webhook on `kiwideskVoice` that POSTs to a Pages deploy hook — its
URL kept in Sanity, never here. On a withdrawal, also delete the
older Pages deployments that carry the voice, since each stays
reachable at its own `pages.dev` URL. Delete the photo asset in the Studio
after the document. The voices committed before #2369 remain in
git history; rewriting it is the owner's call for a voice that
withdraws.

## The gallery's look format

**The gallery's "Needs a newer KiwiDesk" label follows the app's
look format.** `APP_LOOK_FORMAT` in `site/src/lib/looks.ts` equals
`LookDocument.currentFormat`, moved in the change set that bumps
it; `scripts/check-site-tokens.py` ▸ `check_look_format` holds the
two equal, and `site.yml` takes `LookDocument.swift` as a path
input so the check fires when the Swift side moves. Equal on
`main`, ahead of the release that ships a bump, is safe only while
KiwiDesk-Looks' `lookcheck.py` refuses a look newer than its
`keys.json` and that file syncs at a release: a change to that
sync ties this constant to the release stamp instead, in the same
sitting.
