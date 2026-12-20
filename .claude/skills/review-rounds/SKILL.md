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
- **Include a speed review** (owner, 2026-12-20): at least one
  `auditor` area that questions the logic for speed. Its brief asks
  of each path that runs often or that the user waits on: is the
  work needed at all, is it done more than once, can it wait, be
  batched or leave the main thread, does one slow app hold up the
  others, and would a different approach replace it? It asks for
  these as "measure first" findings (step 4) and lists the open
  performance issues as already reported. It belongs to a QA period
  the owner starts, not to every release.
- **Budget:** at most six agents at once. Audits that need the
  gate slot, a profiler or the owner's desk wait for the
  orchestrator's go; reading audits do not.
- **Order is yours, not the owner's.** Sequencing that does not
  change the outcome is decided and stated in one line. Prefer
  the order that gives the better-checked result over the
  faster one.

## 2. Brief each audit agent

Spawn an `auditor` per area, or the roster agent the area names.
Every brief carries the limits in
[subagents.md](../../rules/subagents.md) ▸ Briefing a read-only
agent, and adds:

- the area, the excluded paths, and the findings already
  reported, so the agent builds on them rather than repeating
  them;
- for an agent other than `auditor`, the per-finding block of
  `.claude/agents/auditor.md` ▸ Report.

Copy each report into the plan folder as it lands.

## 3. Check the Highs yourself as they land

Before telling the owner about a High, read its code. Record the
check under the finding. Audit Highs are often overstated, in the
shapes the overstatements bullet of `.claude/agents/auditor.md` ▸
What not to flag lists.

Report a High to the owner only as confirmed, partly confirmed or
open, never as the agent's word.

## 4. Verify every finding adversarially

When the audits are in, start fresh `verifier` agents, which did
not write the findings; brief them as in step 2. Chunk by **code
area**, not by audit dimension, so one verifier sees every claim
about the same files. Give every finding an id before chunking
(an auditor's `A<n>`, prefixed with its area), so a verifier can
merge them by id. Each verifier follows
`.claude/agents/verifier.md` ▸ Procedure: it tries to refute each
finding, gives a verdict with evidence, merges findings with one
root cause, picks the fix and names one next step.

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
