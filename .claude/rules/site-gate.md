---
paths:
  - "scripts/check-site-tokens.py"
  - ".github/workflows/site.yml"
  - "scripts/protect-main.sh"
---

# The site gate

Part of [site.md](site.md), which holds the
family's shared rules and its index.

**The guard that the feed is actually served lives on the site
gate, and it has to.** `site/**` is on `.github/ci-ignore.txt`,
so a change confined to the site skips the macOS jobs — which is
precisely the change that could delete the feed. A Swift suite
reading it would therefore be unable to fire for the edit it
watches, and `CiPathFilterTests` refuses that placement outright.
`scripts/check-site-tokens.py` checks it instead, against the
BUILT output, and `site.yml` runs on every `site/**` PR. Read
`scripts/build-app.sh` for the shipped URL rather than restating
it — a guard agreeing with its own literal is how the two would
drift apart while staying green.

**`Build site` is a required check on `main`, so `--auto` waits for
it.** On a change confined to `site/**` the macOS jobs skip, and
without this `gh pr merge --auto` lands before the build reports.
`site.yml`'s `pull_request` trigger therefore stays unfiltered: a
`changes` job applies the `push` trigger's `paths:`, the one list of
the site's inputs, and skips the build on a PR outside it, which is
what lets a Swift-only PR through (`SiteGateRequiredTests`).
`scripts/protect-main.sh`'s `CONTEXTS` requires it. Anything the gate
runs, imports or reads outside `site/` joins that one list, since a
wrong skip passes the check with nothing built;
`check-site-tokens.py` ▸ `check_gate_inputs` holds the list to the
shapes its header's item 11 names, on this gate for the reason the feed
check is, and a read of any other shape is review's. Write an entry as
a plain `- "path"` or `- "dir/**"`: the filter builds on anything else
and this gate refuses it.

The price is accepted: a red on this gate blocks the merge with no
override, so a site gate that reads a remote source (the voices'
Sanity read, [site-build-reads.md](site-build-reads.md)) can hold every site and docs PR until that source
recovers. A gate step reading a remote source says what it does when
the source is down.
