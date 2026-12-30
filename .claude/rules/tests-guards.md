---
paths:
  - "Tests/**/*Seam*Tests*.swift"
  - "Tests/**/*Wiring*Tests*.swift"
  - "Tests/**/*Census*Tests*.swift"
  - "Tests/**/*Guard*Tests*.swift"
  - "Tests/**/*Parity*Tests*.swift"
  - "Tests/**/*Routing*Tests*.swift"
  - "Tests/**/SourceScan*.swift"
  - "scripts/mutate"
  - "scripts/mutation_scope.py"
  - "scripts/mutation_switch.py"
  - "scripts/gate-hook"
  - "scripts/discard_guard.py"
  - ".claude/agents/guard-prover.md"
---

# Guards: proving, not owed, removing

Part of [tests.md](tests.md), which holds the
family's shared rules and its index.

## Running the `guard-prover`

**Spawn it with `isolation: "worktree"`, or run it alone.** It
breaks working source on purpose, so unisolated it is mutating
the tree every other agent is reading, and a run that is
cancelled or dies on a timeout leaves the sabotage behind.
**Run alone means through `scripts/mutate`, on a committed
tree** (owner, 2026-10-23): a hand-written driver that restores
with `git checkout --` resets a file to HEAD and wiped
uncommitted fixes several times. The harness refuses a tree
that differs from HEAD and restores from the bytes it read
(`MutateScriptTests`), and `scripts/gate-hook` refuses a command
that runs any other discarding script on a dirty tree
(`DiscardGuardScriptTests`). A
proof that skips the build is `scripts/mutation_scope.py`'s call,
read from the built object files, never a claim a spec makes: a
guard comparing source text with compiled code reds without a
rebuild on a change it cannot see (#4492, `MutateScopeTests`).
`--switched` proves a long list from one build (#4501,
`ExecTestsMutateSwitched`). Whether a row can be switched is
`scripts/mutation_switch.py`'s call, never a spec field, and a new
shape it cannot switch gets a reason of its own that the run prints.
Accept a switched verdict only where no switch can change it: a red, or
a GREEN whose mutated code ran; every other row is proven the plain
way. Keep switched source inside the scratch copy, and put the sources
back before any test runs, since guards read them. `--rebuild` settles
a verdict in doubt. The
obligation is stated here whole for a caller outside a review round;
inside one, [the `review-change`
skill](../skills/review-change/SKILL.md) owns the sequencing and the
argument, and `.claude/agents/guard-prover.md` owns what the agent
itself does about it.

**Hand it the commit to prove, and every guard at once.** Commit
the change's current head first and name that sha in the spawn:
a prover that ran on an earlier commit reports coverage of code
later fix rounds changed. The agent runs the whole batch as one
`scripts/mutate` run rather than a gate wait per mutation (owner,
2026-10-18). The harness starts an isolated worktree at `main`,
never at your branch, so the agent proves in a tree of its own
at that sha, built and removed by its step 0; never brief it to
check out or detach a commit.

**Remove an isolated prover's worktree and its branch once it
reports or is stopped** (owner, 2026-10-16). The agent removes
its own proof tree; the harness worktree it leaves unchanged is
sometimes left behind locked anyway (2026-10-21), and such
leftovers pile up in `.claude/worktrees/`. First check that the
worktree's HEAD and its `worktree-agent-*` branch hold no commit
that is on no other branch (`git branch -a --contains <sha>`);
an uncommitted change there is a mutation, discarded with the
tree. Then run `git worktree remove --force --force <path>` —
the harness leaves a finished prover's worktree locked, and a
locked one needs the flag twice — and `git branch -D <branch>`
from your own worktree.

## Not owed

- A test per branch of a `switch` the compiler already
  enumerates.
- A test asserting what the type system guarantees.
- A second test of one invariant at another altitude, unless the
  two fail apart — say so in the docstring when they do
  (`AppFontResourceTests`' `kiwiDeskGlyph` asserts the map and
  the font separately because a map can name a ligature the font
  lacks — the suite name is its own span so
  `RuleCitationTests` resolves it).
- **A drawn VALUE.** A source-scanning clause pins the SHAPE a
  decision has, never the number or token it currently resolves
  to: *no `.font(` anywhere in this run* is a guard, `.font(
  .footnote)` is a tax. The two are told apart by asking what a
  deliberate retune does — a shape clause stays green through
  every retune and reds on the regression, a value clause reds
  on the retune and catches no regression at all, because
  nobody changes a chevron's weight by accident and the author
  who changes it on purpose simply edits the test to agree with
  themselves. It is not free to keep: every such clause bills a
  `guard-prover` run ([tests.md](tests.md)) each time the value moves,
  which is how #1021 spent three of them on one afternoon's tuning.

  What that leaves worth pinning, all of them shapes: that a
  decision has ONE home (`Chrome` carries no `font:` payload);
  that a call site ROUTES through the seam rather than
  re-deciding (`SettingsTheme.` — the token family, never which
  token; `SettingsDrawerHeader.tier`); that a chain applies the
  seam EXACTLY ONCE, since a positive needle stays green beside
  a literal appended after it and SwiftUI draws the last one;
  and that a slot is not drawn at all (no `Text(` in an
  `accessory:` closure).

  **A value swept up by a CONTIGUOUS needle is not a value
  pin** — the keyboard map's conflict suite, deleted with the map
  in #4152, ran one needle from `if isConflicted || isOverwritten {`
  through the stroke, because a cut ending at the `{` passed on a
  branch that kept its condition and stopped drawing. The geometry inside it is
  glue holding the needle contiguous, not an assertion; say so
  in the needle's own comment, and do not split it out.

  **In a NEGATIVE clause a value pin is fail-open, not a
  tax.** The floating preview card's suite, deleted with the
  card in #4152, spelled a container's whole padding chain to
  locate the row it then asserted was unnamed; retuning any one of those
  paddings innocently stopped the needle matching, so the clause
  passed while the regression it named landed. A negative clause therefore
  locates its subject by something the subject cannot lose —
  a brace-balanced run, or a count over the file — never by a
  value that a later tuning is free to move.

  **And the argument still gets written down** — in the source
  docstring where the value is chosen, which is where a reader
  retuning it will be. Deleting the clause deletes the tax, not
  the reasoning.

## Removal

**Runtime is not the criterion, and a test that merely looks
trivial is not a candidate.** A periodic impulse to delete the
sleep-heavy suites is worth resisting once, in writing: a
`Task.sleep` inside a hang-guard costs a passing run nothing (the
poll exits the instant the condition holds — see [tests.md](tests.md) ▸
Async tests), and where a suite sleeps *deliberately long*, the gap
between a short watchdog and a long sleep **is** the assertion.
`ExecTests`' dedup coverage is the case in point: it is the only thing
holding the #467 contract that caps a wedged receiver at one stuck child
instead of thousands, and its cost is seconds on a suite already bounded
by its slowest suite, not its sum.

Pure-maths and enum-mapping suites are likewise cheap and are
only "unbreakable" as a claim about today's implementation.

Three questions actually decide it:

1. **Would it have failed on a defect this repo shipped?**
2. **Does anything else watch the same invariant?** A test that
   is the only net is load-bearing however thin it reads.
3. **Does it test the code, or the fixture?** This is the real
   removal criterion and has nothing to do with runtime — a
   classify-change once flipped fixture ownership and left two
   canaries green while testing nothing (#116).

A scan for a **retired** API is not dead-path coverage; it is
what keeps the path retired, and the same holds for the
first-run and managed-config adoption suites — "no user reaches
that phase any more" is precisely why nothing but a test would
notice it breaking.
