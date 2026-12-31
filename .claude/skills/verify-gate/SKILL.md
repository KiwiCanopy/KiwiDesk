---
description: Run KiwiDesk's verification gate — debug build, the touched test suites (the full suite where no PR gates the push), lint, the warning ratchet (AGENTS.md §3, the Verify step), plus the release build when the change touches concurrency or `#if DEBUG` code. Use before any commit or PR.
argument-hint: "[optional: file/dir to scope the lint]"
---

Run KiwiDesk's verification gate — the Verify step AGENTS.md §3
delegates here — in order, and report the result of each step.
Stop and surface the failure the moment a step fails; do not
continue to later steps.

## Which gate the change earns

Default to the gate below. Its exceptions, and how much of the
suite a change runs locally:

- Read `.github/ci-ignore.txt`. Never restate that list here — it
  is the one authority, shared with the `changes` job in `ci.yml`,
  and `CiPathFilterTests` is what keeps it honest.
- If `git diff --name-only` against the base is **entirely**
  inside that list, the Swift gate cannot be affected: nothing the
  build, the lint or the suite reads is in it. Skip steps 1–3.
- **A change entirely inside `docs/` takes CI as its gate**
  (owner, 2026-10-16): push, open the PR and arm auto-merge
  without a local `swift test` or site build. CI runs the same
  checks — `Build, Lint & Test` reads `docs/` because
  `RuleCitationTests` and `InstructionPinTests` resolve the paths
  rule files pin there, and `Build site` builds the pages — and a
  red PR cannot merge, so the local run only finds the failure a
  few minutes sooner while holding the machine-wide gate slot
  other sessions wait on. Fix a red and push again. Still run
  `scripts/unreleased-strip --check` locally: it takes a second.
  An edit to an indexed page also owes `scripts/docs-index`, and
  again after a rebase onto changed docs
  ([docs.md](../../rules/docs.md), #3213). The regenerated
  `Sources/KiwiDesk/Resources/DocsIndex.json` is generated
  output, so a diff of `docs/` plus that one file is still this
  case; `scripts/docs-index --check` is the local check.
- **Anything else runs the gate.** `AGENTS.md`,
  `.claude/rules/**`, `.claude/agents/**` and this skill tree are
  instructions every session reasons from, and a prose-only edit
  to them has already shipped a dangling citation; code, tests and
  `site/` need it besides. For a diff confined to `.claude/` and
  `AGENTS.md`, the suites that read them are
  `scripts/ci-instruction-filter`'s, which CI's instruction lane
  runs (#2712).
- **A change that lands through a PR takes CI's full suite as
  its step 2** (owner, 2026-11-18, amending the 2026-10-25 rule
  that ran it locally alongside the first push). Several lanes
  share the one machine-wide gate slot, and the local whole-suite
  run was the longest wait in it. Run step 1, step 3 (its catalog
  checks included) and, in place of step 2, `swift test --filter`
  over the suites the diff touches plus `--filter "$census"`
  (filters add up), after `census=$(scripts/census-filter)`
  succeeds: an empty pattern runs every test. The
  census suites (a symbol lookup, a button style, a seam's
  `allowed` map) read files no filter names, so they carry
  `.tags(.census)` and that script lists them (#4013); the
  toolchain takes no tag filter. The set (383 suites) took 114 s
  under the gate slot on 2026-12-18; a much longer run means it
  grew. When the lane is done and reviewed, push, open the PR and
  arm the merge. A scan the tag misses can still red only in CI:
  read the failing test's name out of CI's log, fix it locally,
  rerun the filtered suites plus the suite that went red, and push
  again. Mutation proving (`scripts/mutate`) stays local: CI does
  not run it.
- **A macOS job whose note says it "was not acquired by Runner" got
  no Mac**, and is neither the change's red nor a flake. Where
  nothing else in the run failed, wait: `rerun-lost-jobs.yml` starts
  it again once the run is over, up to five tries in all
  (packaging-and-release-ci.md). Beside a real red it stays: fix the
  red first.
- **A CI red is a flake candidate only** when the failing suite is
  one the diff does not touch and it passes `--filter`ed locally.
  A red in a touched suite is the change's own: fix it, no rerun.
  A candidate gets one `gh run rerun <id> --failed`, never a loop.
  If the rerun is green, file the flake through the `file-issue`
  skill the same turn, quoting the decisive log line and naming
  which shape of `tests-timing.md`'s wall-clock bullet it matches (an
  age read against the wall clock is the usual CI-only cause). An armed
  auto-merge lands the PR on that green rerun, with the flake issue
  still open; that is intended.
- **Run step 2 whole, locally,** when no PR gates the push
  (a direct push; `scripts/release.sh` runs it itself when
  `scripts/ci-passed` cannot ask CI), when CI is unavailable,
  or when a late red would be expensive — for example right
  before handing the owner a device build. Say in the report
  which of these applied.
- **Additionally**, when a gated change touches `site/` — or
  `docs/` beside code — run the site build: `npm ci && npm run
  build` in `site/`. It is a separate gate, not a substitute: a
  missing Starlight frontmatter block breaks the site and no Swift
  test can see it.

Say in the report which gate you ran and why.

## Fast inner loop

Heavy steps queue machine-wide: `scripts/gate-hook` runs every
`swift build` / `swift test` whole under `scripts/gate-lock`,
one at a time across all worktrees, so parallel sessions stop
throttling the machine. Queue wait plus the suite can pass the
Bash tool's 10-minute cap — run the test step and the ratchet
check below with `run_in_background`. A step that says "gate busy" is waiting,
not hung; don't kill it or run around it. It waits up to two hours;
a leading `KIWIDESK_GATE_WAIT=<seconds>` changes that for one
command. One session queues one heavy command at a time, the short one
or the one a PR waits on first: every session takes its turn at the same
slot, so a long list started early holds back your own short ones and
everybody else's. On low disk the gate
first clears idle worktrees' build output (`scripts/prune-builds`,
#3186) and logs one line saying so.

1. `swift build`
2. `swift test -q` (the full suite — a PR-gated change runs
   only the `--filter`ed suites, per the gate section above.
   One command — the old two-command split died with the #494
   tail-hang fix; the history is in
   `.claude/rules/tests-machine.md`, the test conventions in
   `.claude/rules/tests.md` and the siblings it indexes. `-q` drops the
   ~20k per-test progress lines a green full run prints (#1140); failure
   issues and the run summary still print, and a red run is re-run
   `--filter`ed for detail)
3. `scripts/lint.sh $ARGUMENTS` (omit the argument to lint the
   repo)

`scripts/lint.sh` prints warnings that are not failures — only
its **exit code** decides.

**A gate script runs its tests only after its own build
succeeded** — chain them with `&&` or run the script under
`set -eo pipefail` (a `| tail` hides the build's status from
`set -e` alone). `swift test --skip-build` after a failed build
tests the previous binary, so its green says nothing about the new
code; three lanes read such a run as a pass on 2026-12-21. The
backstop is `scripts/gate-bin/swift`, which `gate-lock` puts first
on `PATH`: after a `swift build` that failed or never built the
tests, it refuses that `--skip-build` (#4205). Its header names
what it cannot see.

**A compiler warning reds CI even though step 1 passes (#1594,
#1596).** `ci.yml`'s Build and Test steps ratchet
(`-warnings-as-errors`, deprecations excepted) and step 1 above
does not, so a new warning — in `Sources/` or `Tests/` — is a
red PR after a green local gate.
Worse, SwiftPM re-emits nothing for a module it did not
recompile, so a warm tree hides it from a re-run. A change that
lands through a PR leaves this check to CI's Build and Test steps
(owner, 2026-11-18); a red there is fixed locally and pushed again.
Run it before pushing when no PR gates the push, under the same
conditions as the whole local step 2 below:

```
scripts/warning-gate swift build --build-tests \
  --scratch-path .build/ratchet \
  -Xswiftc -warnings-as-errors \
  -Xswiftc -Wwarning -Xswiftc DeprecatedDeclaration \
  -Xswiftc -driver-batch-size-limit -Xswiftc 75
```

The folder of its own keeps both builds warm: SwiftPM recompiles when
the flag set changes, so flipping flags on one `.build` rebuilds the
package each way (#1596), at the cost of a second build folder (3.7 GB,
measured 2026-11-07). Being warm is also its trap: only the run that
compiled a file reports its warnings, so clear a red by fixing it,
never by re-running.

`scripts/warning-gate` fails on a warning `-warnings-as-errors`
cannot promote — an isolation inherited from an SDK class
(#1780) — as CI's steps do.

Step 1 keeps its bare command deliberately: `VerifyGateParityTests`
scrapes it and requires the identical line in `scripts/release.sh`,
which the ratchet deliberately exempts. `release.yml` verifies the
tag with ci.yml's parallel split instead of this list
(`ReleaseTestPartitionParityTests`,
packaging-and-release-release-cut.md).

## Release build — conditional

4. `swift build -c release`

The release build enables the optimizer and stricter concurrency
diagnostics (e.g. non-Sendable captures in `@Sendable` closures)
that the debug build silently misses. CI runs it on `main` after
the merge and never on a PR (#4493), so **this step is the only
release build before the merge**.

Run it locally when the change touches concurrency, `@Sendable`
boundaries or `Sendable` conformances, or adds or edits an
`#if DEBUG` block or a use of a symbol declared in one, which only
this build refuses: a miss reds `main` and stops the next release cut
until it is fixed. Otherwise skip it, and say in the report that it was
skipped and why. Run it locally anyway for anything landing without a
PR, where no check gates the push.

## Report

End with a one-line PASS/FAIL summary per step, marking step 2
FULL or FILTERED (naming the filter) and step 4 PASS, FAIL, or
SKIPPED (with the reason). On any failure, show
the relevant compiler/test/lint output and stop — the gate has
not passed.
