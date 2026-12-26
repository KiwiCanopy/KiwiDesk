---
description: File a KiwiDesk GitHub issue the way an agent must — render the template body by hand, then file it through `scripts/file-issue` with its Type, Priority, Effort and milestone. Use whenever creating an issue with `gh`.
argument-hint: "[template: bug_report|feature_request|report_docs|collector]"
---

File a GitHub issue for this repository.

**Why the template is reproduced, not skipped.** GitHub applies a
`.yml` form only when a human opens the *New issue* page, so
`gh issue create --body-file` starts from a blank body (observed
2026-08-02, `gh` 2.x). The template's fields are the questions a
maintainer needs answered before triaging — the macOS version and
the other AX tools running are what half of KiwiDesk's bug reports
turn on — so skipping them skips the questions, not just the
formatting.

**Which template.** Pick by what the issue *is*: `bug_report` when
something shipped behaves wrongly (including a guard that cannot
fail — the repro is the mutation that ought to red it),
`feature_request` for new or retuned behavior, `report_docs` for
prose. `config.yml` turns blank issues off, so those three are the
only way in. Each is written for a **user**, so an internal
engineering issue answers the fields that fit awkwardly honestly
from the dev machine rather than dropping them or inventing a new
shape.

## 1. Render the template

The template to use is `$ARGUMENTS` (pick per "Which template"
above if not given). Read it and reproduce it — the three reporter shapes
live in `.github/ISSUE_TEMPLATE/$ARGUMENTS.yml`, while `collector`
is ours rather than a reporter's and lives in
`templates/collector.yml` beside this skill, out of the chooser
GitHub builds from `.github/ISSUE_TEMPLATE/` alone. Never route
an issue to `collector` on your own reading — it groups work
instead of reporting it, so the owner names it:

- each `label:` becomes a `###` heading, in declared order,
  answered honestly — an internal issue answers the user-shaped
  questions from the dev machine, never drops them;
- the template's `title:` prefix goes on the title.

## 2. Decide the four, then file

```sh
scripts/file-issue --title "<prefix> <title>" --body-file <file> \
  --type <Bug|Feature|Task> \
  --priority <Urgent|High|Medium|Low> --effort <High|Medium|Low> \
  --milestone <title>
```

The Type is the template's `type:` value. The ladders below decide
Priority and Effort, and the section after them the milestone. Each
is given or declined, never left out: `--no-milestone` when the
release does not wait for it, and `--no-fields` for a `collector`,
which sequences work rather than being work.

The script checks all of it before it creates anything, reads the
four back, and prints the number. Exit 3 means the issue exists but
lacks something: run the `--issue <n>` command it names, never the
filing again. Exit 4 means the create went unanswered, and a killed
run whose stderr names no issue may have created one: look for the
issue before filing again. The same command retriages an issue that
already exists, `--no-milestone` clearing the one it has.

### The Priority ladder

Read it against the milestone's current contents, which are the
authority on what the release has actually committed to:

- **Urgent** — blocks the next release, or daily use is broken
  now.
- **High** — the release's own work: an issue the milestone
  already carries, or a defect that belongs beside one.
- **Medium** — the quality bar behind it: localization and
  terminology defects, docs parity, test debt, polish the
  release wants but does not gate on.
- **Low** — deferred, icebox, or blocked on the OS; behind the
  release deliberately.

### The Effort ladder

The honest size of the fix, not its importance:

- **Low** — one sitting: a pin, a caption, a rename with a
  parity guard, a worksheet fix.
- **Medium** — a lane: one subsystem, its tests and its review
  round.
- **High** — a dedicated session or more: cross-subsystem, a
  new surface, or an unscoped investigation.

## 3. The milestone, or deliberately none

This is a triage decision with its own question.
**A milestone says which release must not ship without this.** It
is not a second priority: Priority ranks work *within* a release,
the milestone decides whether the release *waits*.

- **Set the open milestone of the release that must not ship
  without it** for a defect a user can meet in a shipped surface,
  a terminology or docs error that would ship wrong, or work that
  milestone already carries.
- **Leave it empty** for new behavior deliberately deferred, an
  icebox idea, or anything blocked on the OS. Empty is an
  ANSWER — it says the release does not wait for this — so
  decide it rather than skipping it.

List the open ones first; a closed milestone is a release that
already shipped:

```sh
gh api repos/{owner}/{repo}/milestones --jq '.[].title'
```

Read the bar off the milestone's current contents, not off the
two lines above: `gh issue list --milestone "<that milestone>"`
is the authority on what the release has actually committed to,
and a ladder restated here would rot against it.

A collector issue takes a milestone when it scopes a release
(`#663` does) — it only skips Priority and Effort.

An open issue's empty milestone is not final. When its fix lands on
`main`, `scripts/issue-release-state` labels it `fixed-on-main`,
which says no published release has the fix yet, and gives it the
next release's milestone if it has none; never set or remove that
label by hand
([packaging-and-release-issue-state.md](../../rules/packaging-and-release-issue-state.md)
names the one exception). An issue closed by hand gets the label only
when the owner closed it as completed and it has a version milestone,
so set the next release's where the work landed through pull requests
that did not close it. Close an issue no change fixed as not planned
or duplicate. A reopened issue keeps its milestone and that release
waits for it; move it if that release is already out.
