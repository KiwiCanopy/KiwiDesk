# Contributing to KiwiDesk

Thanks for helping! KiwiDesk is designed so that both humans
and AI coding agents can contribute safely: small focused
files, strict linting, and a heavily unit-tested core.

## Getting Started

```sh
git clone https://github.com/KiwiCanopy/KiwiDesk.git
cd KiwiDesk
./scripts/install-hooks.sh   # lint + locale checks, no commits on main
swift build
```

Requirements: Xcode 27+ (Swift 6.4); the app runs on macOS 14+.

To run your build, quit any KiwiDesk that is open, then:

```sh
./scripts/build-app.sh
open .build/app/KiwiDesk.app
```

macOS asks for the Accessibility permission. Without a signing
certificate in your keychain it asks again after every rebuild;
`scripts/build-app.sh` says how to keep the grant.

[docs/architecture.md](docs/architecture.md) shows how an event, a
command and a setting travel through the code. Read it before your
first change.

## Ground Rules

The binding style and workflow rules live in
[AGENTS.md](AGENTS.md), and the per-subsystem guardrails one
level down in [`.claude/rules/`](.claude/rules/) — AGENTS.md §5
indexes every one of them, so start there and follow the link for
the subsystem you're touching. The short version:

- **File size:** aim for 100–250 lines per Swift file; the
  pre-commit hook errors above 350.
- **Line length:** 79 characters, enforced by `swift format`
  and `scripts/lint.sh`.
- **One responsibility per type.** Layout math stays pure and
  testable; AppKit/AX code stays at the edges.
- **Every layout/state change needs tests.** Pure logic
  (layouts, state, parsing) must be covered; AX/GUI glue is
  exempt where CI cannot exercise it.
- Before pushing, run `swift build`, the test suites your change
  touches (`swift test --filter <SuiteName>`) and
  `./scripts/lint.sh`. CI runs the full suite on your pull request
  and blocks merging on red.

## Licensing Your Contribution

KiwiDesk is licensed under the
[Business Source License 1.1](LICENSE). Contributions come in
under the [Contributor License Agreement](CLA.md): a
**non-exclusive** grant — you keep your copyright and may reuse
your own work anywhere — that lets the Licensor relicense your
contribution together with the rest of the Licensed Work,
including under the Change License on the Change Date and under
a commercial license. Read it before your first pull request; it
is short.

Signing happens in the pull request: a bot comments on your
first PR, you post the sentence it asks for, and the check turns
green. It asks **once** per GitHub account. A statement posted
from your account is yours whether you typed it or an AI agent
acting for you did (CLA § 10) — so read the document before
letting a tool answer the bot. A company contributing through
its employees sends the Licensor a signed copy naming them; each
of them still signs on their own first PR (CLA § 11).

Sign each commit off with `git commit -s` as well. That
`Signed-off-by` line certifies the
[Developer Certificate of Origin](https://developercertificate.org)
— a fixed text about *your right to submit the code*, which
grants no relicensing right on its own; the CLA is the grant,
the sign-off is the per-commit provenance record.

## Using AI Assistants

AI coding assistants are **welcome and encouraged** here. Much of
the repo is set up specifically to make them productive:
[AGENTS.md](AGENTS.md) at the repo root, plus the committed
`.claude/rules/` (path-scoped conventions), `.claude/skills/`
(verify/review workflows) and `.claude/agents/` (the review and
specialist agents), teach an assistant KiwiDesk's conventions so
its output lands on-style instead of generic.

All three are committed and need no install step — Claude Code
picks them up from the clone. If you work in Codex, run
`./scripts/sync-agents.sh` once to generate the TOML mirror in
`.codex/agents/` from the same Markdown; re-run it after editing
an agent. Cursor and other assistants read `AGENTS.md` and the
rule files directly.

The agents are hand-written for this repo rather than pulled from
a catalog, and each one routes to the rule file that owns a
subsystem instead of carrying its own copy of the rules — see
[`.claude/rules/subagents.md`](.claude/rules/subagents.md) before
adding or editing one.

One rule, though: **understand what you submit.** A pull request is
yours regardless of how it was written — know what your change does
and why, and be able to talk through it in review. Please don't
"vibecode" a PR full of generated code you couldn't explain. Treat
the assistant as a fast pair-programmer, not an author you
rubber-stamp.

And before you push, actually run it — build and launch KiwiDesk,
exercise the change, and confirm it behaves the way you intend.
Green tests aren't proof for anything user-facing.

## Before You Start

I'd rather nobody's effort goes to waste, so please agree on the
work in the issue before you write the code.

**Every change starts from an issue.** Please don't send a PR for
a feature or fix that has no issue yet — open one first. The
tracker is where everyone sees what is being worked on and what
is coming next, and work that skips it is invisible to both.
A typo or a broken link is the one exception.

**Settle the design first.** If an issue still needs design —
what it should look like, how it should behave, which approach to
take — discuss it in the issue's comments. It is ready to build
once I've written a `### Ruling` section into the issue body.
A PR for an issue without a ruling may be closed unreviewed,
however good the code is.

**Claim it before you start.** When an issue is clear (a ruled
feature, or a bug whose fix is obvious), leave a comment saying
you're taking it and roughly how long you expect it to take.
I'll assign it to you, so nobody else starts on the same thing.
Opening a draft PR early is the best way to show progress.

**Claims can lapse.** If a claim runs well past its estimate with
no update, comment, pushed branch or draft PR, I may hand it to
someone else. How long I wait depends on the issue: a severe bug
can be reassigned within days, while a quiet feature can wait
longer. A short "still on it" comment keeps a claim alive. Please
don't take over a claimed issue yourself — ask in the issue and
I'll decide.

**Show what you built.** An external contributor's PR that
changes anything visible — the Settings window, the bars,
borders, animation — attaches a short screen recording to its
"How I verified" section (a screenshot is enough for a static
change).

## Branching & Pull Requests

**Branch naming:** follow Conventional Commit types with kebab-case
descriptions. Examples:
- `feat/scrolling-snap-mode` — new feature
- `fix/z-order-on-monitor-change` — bug fix
- `refactor/layout-math` — code restructure (no behavior change)
- `docs/update-cli-guide` — documentation
- `test/animation-timing` — new tests
- `chore/upgrade-lua` — build/maintenance

Branch from `main` and keep one focused change per branch. Separate
refactors from features (review them independently).

**Pull request process:**
1. Fill in the PR template (checklist of tests, docs,
   linting).
2. Commit messages follow Conventional Commits format
   (see [AGENTS.md](AGENTS.md) §3).
3. CI (build, lint, test) must pass before merging.
4. Address feedback from code-reviewer and
   architect-reviewer agents (see [AGENTS.md](AGENTS.md) §3)
   before opening a PR.

## Reporting Issues

Use the [issue templates](.github/ISSUE_TEMPLATE/) when opening
an issue. GitHub will prompt you to choose a template.

**Bug reports** capture macOS version, KiwiDesk version/commit
(`kiwidesk --version`), repro steps, expected vs. actual
behavior, and relevant logs (`kiwidesk get_state`,
`get_layout_info`, and system log lines). The template walks
you through the details.

**Feature requests** should describe the **use case** and
**problem it solves** (not just the feature itself). Check the
**Status** note at the top of the
[README](https://github.com/KiwiCanopy/KiwiDesk) first to see
what already ships and what's still in progress.

**When it's fixed**, the issue closes as soon as the fix is on
`main`, and carries the label `fixed-on-main` while no release has
it. Once one does, the label comes off, and if you opened the issue
you get a comment naming the version.

## Vulnerability Reports

Not in the issue tracker, please — see
[SECURITY.md](SECURITY.md).
