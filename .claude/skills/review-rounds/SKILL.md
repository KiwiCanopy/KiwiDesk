---
description: Run a repo-wide QA period for KiwiDesk — plan the audit areas, fan out read-only audit agents, verify every finding adversarially, and hand the owner one ranked list to rule on before anything is filed. Use when the owner asks for review rounds, a repo-wide audit, or a quality pass between releases.
argument-hint: "[optional: areas to include or leave out]"
---

A QA period is three passes — audit, verify, rank — and the owner
rules between the last two. Each pass is read-only; nothing is
filed and no code changes until the owner has ruled.

## 1. Plan before spawning

Write the plan in the private `plan/` folder (never committed to
this repo): the areas, the agent for each, the order, the budget.
Show the owner a short version and start on their word.

- **Find what already runs** before choosing areas: the scheduled
  audits in the private automation, the docs audit, any earlier
  loop. An area they cover is skipped, not doubled.
- **Leave out code still in flight.** Ask the orchestrator which
  PRs are open and which paths they touch; exclude those paths
  in every brief. They get a last round of their own once they
  land, from a fresh pull of `main`.
- **Pick areas by seam, not by folder alone.** Good areas: one
  architecture pipeline each (`docs/architecture.md`), code
  health per target, test health per target, localization,
  comments, modern API use, build and CI, the dev workflow
  itself. Pick the agent the roster names for each
  ([subagents.md](../../rules/subagents.md)); a new agent type
  earns its place only by that file's test.
- **Budget:** at most six agents at once. Audits that need the
  gate slot, a profiler or the owner's desk wait for the
  orchestrator's go; reading audits do not.
- **Order is yours, not the owner's.** Sequencing that does not
  change the outcome is decided and stated in one line. Prefer
  the order that gives the better-checked result over the
  faster one.

## 2. Brief each audit agent

Every brief carries the same limits and the same output shape:

- read only: no edit, build, test, profile, app run or post;
- keep the build and test command words out of its shell lines:
  `scripts/gate-hook` queues one that follows a shell separator,
  even inside quotes, so a chained search stalls behind the gate
  slot (the hook's header states the trade);
- the excluded paths, and the findings already reported, so the
  agent builds on them rather than repeating them;
- per finding: file:line, severity, the problem, ONE recommended
  fix with its reason and the runner-up, effort, and whether it
  needs a failing test or a device measurement first;
- a "checked and sound" list, so a clean area reads as checked
  rather than skipped;
- the report written to the scratchpad and returned as the final
  message. Copy each one into the plan folder as it lands.

## 3. Check the Highs yourself as they land

Before telling the owner about a High, read its code. Record the
check under the finding. Audit Highs are often overstated:

- a "blocking wait" that a docstring records as deliberate and
  measured;
- a "duplicate" list where most entries exist nowhere else;
- a cost that looks per-iteration but is bounded by time;
- a "dead" helper that `git log -S` and a grep of both source
  trees show is still read.

Report a High to the owner only as confirmed, partly confirmed or
open, never as the agent's word.

## 4. Verify every finding adversarially

When the audits are in, start fresh agents that did not write the
findings. Chunk by **code area**, not by audit dimension, so one
verifier sees every claim about the same files. Each verifier:

- tries to refute each finding: reads the code, greps the suites
  for a guard that already holds it, and checks the owning rule
  file, `docs/design-decisions.md` and
  `docs/accepted-limitations.md` for a ruling that makes it
  deliberate;
- gives CONFIRMED, PLAUSIBLE or REFUTED with evidence;
- picks one fix and names the runner-up — technical choices are
  the verifier's, not the owner's;
- merges findings with one root cause;
- names one next step: file, fold into another item, failing
  test first, device measurement first, owner ruling, or drop.

A performance claim stays "measure first" until a counter or log
line on the device shows the cost. Never file a cost as fact
from reading alone.

## 5. Rank, then hand over

Merge the verified chunks into one list:

- **A. Owner questions** — only a product, user-visible
  behaviour or wording choice with more than one reasonable
  answer, or a conflict with a recorded ruling. One plain
  sentence, the options, a recommendation.
- **B. User-visible defects.**
- **C. Structure, guards and cleanup**, bundled where items share
  an area and an effort.
- **D. Large refactors.**
- **E. Waiting** — device measurements and the last round.

Each item carries the chosen fix, a priority and a proposed
milestone. Send it to the orchestrator, which puts it to the
owner in one go. A recommendation that would change permissions,
hooks or settings for other people goes in A, evaluated, never
acted on.

## 6. File only on the owner's word

A clear defect — something broken, a missing or vacuous test, a
guard gap — may be filed on your own through the `file-issue`
skill, with milestone, Priority and Effort, and reported to the
orchestrator afterwards (owner, 2026-12-18). Product behaviour,
wording, new features and design choices go to the owner through
the orchestrator first; so does the period's ranked list as a
whole, since it sets milestones. Once ruled:

- milestones are the owner's: last time defects went to the next
  patch release after the one shipping, structure to the next
  minor, large refactors to the next major. Ask for the numbers;
- an item waiting on a failing test or a measurement is filed
  with that as its first step;
- an open owner question is held, then filed with the answer;
- file through the `file-issue` skill. Drafting the bodies can
  fan out; posting stays with one agent, which reads each draft
  first and checks for a duplicate open issue.

## 7. Keep the lessons

A mistake that recurred across the period becomes an obligation
in the rule file that owns its subsystem, written to
[rule-authoring.md](../../rules/rule-authoring.md). A lesson
about running the period itself belongs here.
