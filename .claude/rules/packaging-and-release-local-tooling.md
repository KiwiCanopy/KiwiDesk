---
paths:
  - "scripts/prune-builds"
  - "scripts/prune-tmpdir"
  - "scripts/gate-lock"
  - "scripts/gate-bin/**"
  - "scripts/install-hooks.sh"
  - "scripts/pre-commit"
  - "scripts/mutate"
---

# Packaging: build pruning and git hooks

Part of [packaging-and-release.md](packaging-and-release.md),
which holds the family's shared rules and its index.

## Pruning build output (#3186)

**A script that deletes build output in a worktree (`.build`,
`site/node_modules`, `site/.astro`) calls `scripts/prune-builds`;
it never re-derives the predicate.** The script's header lists the
clauses that make a deletion safe — the gate held for the whole
sweep, no process using the tree, never the caller's tree, idle
build markers — and is their one home. A copy that dropped one
would delete a `.build` under a running compile or a launched
binary. It deletes only regenerable folders, never a worktree or a
branch. The one exception is a script's own scratch worktree, which it
may delete whole. Match the exact name the script generates, never a
prefix, with the id of a process that is itself or gone, and spare a
folder that holds any other worktree: a lane may be named alike
(`scripts/mutate` `dead_copies`, `ExecTestsMutateSwitched` ▸
`sparesOtherTrees`).

**The idle clause takes the newest mtime over all of `.build`'s
children**, never named build files alone: a marker the toolchain
stops writing turns into "never built" on every lane (#3186).

**`scripts/gate-lock` prunes from inside its lock, before the
`exec`, on low disk, and a prune can neither fail nor hang the
gate** — `|| true`, and a timeout that stops the whole sweep's
process group before the gated command runs. The nested
`KIWIDESK_GATE_LOCK_HELD` path skips it. Both scripts find the
lock through `gate-lock --lock-path`, the lock file's one name.
`ExecTestsPruneBuilds` holds each clause and the trigger on
fixture worktrees with a lock of their own.

**Every `swift` a gated command runs goes through
`scripts/gate-bin/swift`**, which `gate-lock` puts first on `PATH`
on both its paths, nested included, after taking every tree's shim
out of it, so a gate script cannot spell the call around it
(#4205). The shim's header is the one home of
its marker clauses. A change keeps every non-gating call a
straight `exec` of the real `swift`, and keeps the refusal on
`--skip-build` alone: the shim may never fail a build or a test
run that builds. `ExecTestsGateSkipBuild` holds the refusal and
its controls through the real `gate-lock`, with a stub `swift`.

**The build tools' `TemporaryDirectory.*` leftovers in a temp dir
go through `scripts/prune-tmpdir`**, whose header is the one home
of its clauses. Every gate run calls it inside the lock on the
gated command's `$TMPDIR`, the dir its tests list at start. A
change to the clauses keeps the age guard, because other sessions
build beside the gate. The call is `|| true` under the script's
own `--timeout` alarm, so a failure never fails the gate and a
stall ends at the alarm (`ExecTestsPruneTmpdir` holds the clauses,
`ExecTestsPruneTmpdirGate` the call inside the lock and the alarm).

## Git hooks

`./scripts/install-hooks.sh` once per clone. The `pre-commit`
hook lints staged Swift, runs the locale checks when a catalog is
staged, and **refuses a commit made while HEAD is `main`** — the
exposure that actually bites is committing to `main` believing
HEAD is a feature branch, and the hook catches that before the
push does.

It predates server-side protection, which the free plan refused
for a private repo (`403 Upgrade to GitHub Pro or make this
repository public`) until the public flip let
`scripts/protect-main.sh` apply #487's ruleset. Both still earn
their keep: the ruleset is what red CI cannot get past, and the
hook is what tells you *before* you have written the commit.

Override a genuinely intended commit on `main` with
`KIWIDESK_ALLOW_MAIN_COMMIT=1`, which names the rule you are
skipping instead of `--no-verify` taking the lint and locale checks
with it.

**A script finds git's own files by asking git** (`rev-parse
--git-common-dir`, `--git-dir`, `--git-path`), never through
`$ROOT/.git`: in a worktree `.git` is a file, and most work here
runs in one (#4034). The hook links into the main checkout, so a
commit in any worktree runs the main checkout's `scripts/pre-commit`
whatever its branch (`ExecTestsInstallHooks`); its helpers come
from the committing worktree, through that hook's
`--show-toplevel` root.
