---
paths:
  - ".github/workflows/ci.yml"
  - ".github/workflows/site.yml"
  - "scripts/ci-release-only"
  - "scripts/ci-passed"
  - ".github/ci-ignore.txt"
  - ".github/ci-instruction-readers.txt"
  - "scripts/protect-main.sh"
  - "scripts/ci-instruction-filter"
---

# Packaging: what a change runs in CI

Part of [packaging-and-release.md](packaging-and-release.md),
which holds the family's shared rules and its index.

## What a change runs: the CI filters

**`ci.yml` filters by exclusion; `site.yml` filters by
inclusion.** Keep it that way. The site build's inputs are a
closed, small set, so naming them is safe. The app's are open, and
an include list there fails *open* — add a directory, forget to
map it, and its suites stop running while CI stays green.
Excluding is the failure this repo can afford: a missing entry
costs runner time, not correctness. That time is the reason the
filter exists: the macOS runners are few, and every pull request
waits for one.

**Gate the expensive jobs, never the trigger.** A workflow filtered
out by `paths-ignore` never reports a check run at all — not
skipped-as-success, absent — so a required status check waits
forever on it. A job skipped by `if:` satisfies one. Both shapes
save the same macOS minutes; only the second survives
`scripts/protect-main.sh` (#487). `ci.yml` therefore always
triggers, and a cheap `ubuntu-latest` `changes` job reads
`.github/ci-ignore.txt` and gates the macOS jobs on its
output — and on its failure too: a gated job's `if:` takes
`!cancelled()` and a failure arm, so a `changes` job that did not
succeed runs everything. The bare `if:` implies `success()`, and a
failed filter would otherwise skip the build and pass the check
with nothing run (#1984, `CiPathFilterTests`). `site.yml`'s
`pull_request` trigger takes the same shape, since `Build site` is
required too; `.claude/rules/site-gate.md` owns it.

**Add an entry to `.github/ci-ignore.txt` only when no test, no
build step and no lint step reads the path** — and audit all three,
not just the first. `CiPathFilterTests` holds the line, checks the
workflow still consults the list and still gates on it, and states
in its own doc comment what it cannot see. Read that before adding
an entry; a deep multi-component path earns much weaker cover than
a whole top-level directory.

**A change confined to `.claude/` and `AGENTS.md` takes the
instruction lane (#2712)**: lint and the suites that read those
paths, never the whole suite or the release build. They cannot join
the ignore list, since tests read them. The `changes` job picks the
lane for a pull request, or a dispatch standing in for one
(`filter_paths`) — `main`'s push run stays the full-suite
backstop, since the lane never passes a tree in full — any other
path clears it, and its job gates on the
filter having succeeded, so a filter that failed runs
everything. The
suites run are `.github/ci-instruction-readers.txt`, held to the
tree both ways by `CiInstructionLaneTests`: a suite that starts
reading `.claude/` or `AGENTS.md` joins that list in the same
change, and a reader the suite's literal scan cannot see — a path
assembled from other components, or one a spawned script reads —
is review's.

**The one whole-CI skip a pull request gets beside the list is the
release's own two PRs, and `scripts/ci-release-only` is the one place that says yes**
(#2106, #4105): the version stamp, on a `chore/stamp-*` branch, and
the sweep `changelog.yml` opens, on a `chore/changelog-*` branch. Its
header owns the clauses and names what gates each tree instead, so a
change that moves one of those owes the skip a fresh look. On a tree
match the tag's test jobs are the first full suite run a stamp's cut
waits for, which is why the tag tests itself. While the sweep skips,
**`Build site` must stay a required check on `main`, and main's push
CI must keep running the full suite on the sweep's merge**, which no
pull request passed in full. A merge made with `github.token` would
fire no push; `main` lets that account merge nothing.

The `changes` job runs the script from the BASE commit and only
for this repository's own branches, so neither a PR nor a fork
judges itself. Whatever a verdict reads — the ignore list, the
sweep's parser, the marker's spelling — comes from the base too, and
every unknown answers no. A new skip clause joins that script
rather than a second exception beside it (`CiStampOnlyTests`,
`CiReleaseSweepTests`).

**A push to `main` skips a tree its own pull request passed in full
(#4012).** `scripts/ci-passed --by-pull-request` owns what that
takes, run from the commit before the push, and anything but a yes
runs everything. Two things keep a yes honest, so never loosen
either: it reads the suite jobs of that one pull request,
which no partial run can fake, and it needs the run's own mark that
the tree it tested was the head's, since a pull request tests a
merge with whatever its base was then. A dispatch never skips: it is
the remedy `ci-passed` prints. The skip covers the suite alone: the
release build reads the filter's own answer, since no pull request
ran it (#4493) (`CiTreeTestedTests`,
`CiTreeTestedWorkflowTests`).

**A path a rule file pins is a path the suite reads.**
`InstructionPinTests` resolves every `paths:` entry in
`.claude/rules/*.md`, glob or literal, so ignoring one makes its
rename a CI-skipping change that reds `main` afterwards. `docs/**` looked
like the safest entry on the list for exactly the wrong reason —
no test opens a docs page, but `localization.md` pins two — and it
reached review before the guard grew a check for it.
