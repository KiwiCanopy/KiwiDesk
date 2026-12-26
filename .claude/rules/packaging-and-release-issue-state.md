---
paths:
  - "scripts/issue-release-state"
  - ".github/workflows/issue-release-state.yml"
  - ".github/workflows/manage-milestones-on-tag.yml"
---

# Packaging: whether a closed issue is released

Part of [packaging-and-release.md](packaging-and-release.md),
which holds the family's shared rules and its index.

## The label says a closed issue is not released yet (#4310)

**An issue closes when its fix lands on `main`, and
`fixed-on-main` says no published release has it yet.** Never keep
an issue open to say that: the open list and the milestone are what
is left to do (owner ruling 2026-12-26).
`scripts/issue-release-state` alone puts the label on and takes it
off, and `.github/workflows/issue-release-state.yml` runs it. Its dry
run, the default, prints what it would change.

**Every run reconciles every issue in question, and a new trigger
does the same.** That is what makes a repeated, dropped or half-done
run harmless, so never pass the workflow an issue number, and never
replace the one concurrency group with one per issue
(`IssueStateWorkflowTests`).

**The label comes off last.** While it is on, the comment is still
owed, so a run that dies in between is finished by the next one
(`IssueStateScriptTests` ▸ `stoppedHalfwayCommentsOnce`). An issue
released without the label is left alone: commenting on it would
reach back into history.

**The closing commit decides which release has the fix, never the
milestone, wherever a commit is known.** Releases have shipped with
no milestone of their own, and a milestone can name a release that
lacks the fix. The version named is the earliest published release
containing the commit, so a late run cannot name a newer one. The
milestone decides only for an issue closed by hand, and there only
when the owner closed it as completed: a reporter may close their
own issue.

**Publication is the boundary, as for every channel in
[packaging-and-release-publishing.md](packaging-and-release-publishing.md).**
A tag, a draft and a prerelease count as unreleased.

**The script refuses to write while the label does not exist**,
since adding a missing label creates it. Create a renamed label
before the change that names it merges.

## What it leaves to a person

- **A revert.** Nothing detects one: whoever reverts a fix reopens
  its issue, which takes the label off.
- **A reopened issue's milestone.** It stays, so
  `manage-milestones-on-tag.yml` refuses the tag until the issue is
  closed again or moved. That is wanted: a fix that shipped broken is
  the release's business.
- **Folding a planned milestone into another.** Move its closed
  issues too; an issue without a milestone gets the lowest open one
  above the latest release, a patch's included.
- **A patch cut from a side branch.** The next-release rule assumes
  releases are cut from `main`; correct the milestone by hand.
