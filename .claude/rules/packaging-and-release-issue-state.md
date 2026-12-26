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

**Only `scripts/issue-release-state` puts the label on or takes it
off**, run by `.github/workflows/issue-release-state.yml`; the side
branch below is the one exception. Run it without `--apply` to see
what it would change.

**Every run reconciles every issue in question, and a new trigger
does the same.** That makes a repeated or half-done run harmless,
and a dropped one too while another runs before a release tagged
since is published. So never pass the workflow an issue number, and
keep every run that writes in the one concurrency group, a dry run
outside it (`IssueStateWorkflowTests` ▸ `coversEveryIssue`). Fix or
rerun a red run before the next release: an issue no run has
labelled by then gets no comment.

**The label comes off last.** While it is on, the comment is still
owed, so a run that dies in between is finished by the next one
(`IssueStateScriptTests` ▸ `stoppedHalfwayCommentsOnce`,
`failedCommentKeepsLabel`). An issue released without the label is
left alone: commenting on it would reach back into history
(`IssueStateVerdictTests` ▸ `historyIsLeftAlone`).

**The closing commit decides which release has the fix, never the
milestone, wherever a commit is known.** Releases have shipped with
no milestone of their own, and a milestone can name a release that
lacks the fix. The version named is the earliest published release
containing the commit, so a late run cannot name a newer one. The
milestone decides only for an issue closed by hand, and there only
when the owner closed it as completed: a reporter may close their
own issue. A hand close later than the tag its milestone points at
gets a warning and no comment, since that milestone may be a stale
one (`IssueStateVerdictTests` ▸ `commitOutvotesMilestone`,
`closedByHand`, `lateHandClose`).

**Publication is the boundary**, never the tag push: a tag, a
draft and a prerelease count as unreleased
(`IssueStateVerdictTests` ▸ `unpublishedIsPending`).

**The script refuses to write while the label does not exist**,
since adding a missing label creates it
(`IssueStateScriptTests` ▸ `missingLabel`). Create a renamed label
before the change that names it merges.

## What it leaves to a person

- **A revert.** Nothing detects one: whoever reverts a fix reopens
  its issue, which takes the label off.
- **A reopened issue's milestone.** It stays. While that version
  is unreleased, `scripts/release.sh` refuses to cut it until the
  issue is closed again or moved, which is wanted. Once it is
  published nothing waits: move the issue to the release that must
  carry the repair.
- **A hand close after its milestone's tag.** The warning asks which
  it is: a release without the fix, so move the issue to the next
  milestone, or one with it, so post `Released in <version>` to an
  outside reporter.
- **Folding a planned milestone into another.** Move its closed
  issues too.
- **An open patch milestone.** A landed issue without a milestone
  gets the lowest open one above the latest release, so it gets the
  patch's: move it if the patch will not carry the fix.
- **A patch cut from a side branch.** The script assumes releases
  are cut from `main`. A cherry-pick is not the closing commit, so
  the label would stay and the comment would name a later release:
  once the patch is published, post `Released in <version>` and take
  the label off by hand, the one case for that.
