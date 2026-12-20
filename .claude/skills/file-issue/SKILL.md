---
description: File a KiwiDesk GitHub issue the way an agent must — render the template body by hand, then set the Type and the Priority/Effort issue fields the web form would have set for a human. Use whenever creating an issue with `gh`.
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

Since the form never runs, its `type:` key
cannot apply either (inferred from that observation, not
separately tested — a filing that does land with a Type set is
news worth updating this line with). So reproduce by hand what
the web form gives a human for free.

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
- the template's `title:` prefix goes on the title;
- any `labels:` the template declares go on the command line
  (`--label …`).

Then:

```sh
gh issue create --title "<prefix> <title>" --body-file <file>
```

## 2. Set the Type

Set it explicitly — `Bug`, `Feature`, or `Task`, matching the
template's `type:` value. `{owner}/{repo}` is literal: `gh`
resolves it from the current repository, so never substitute a
hand-written owner.

```sh
gh api -X PATCH repos/{owner}/{repo}/issues/<n> -f type=Bug
```

## 3. Set Priority and Effort

Skip this step for a `collector` issue — it sequences work rather
than being work, so it takes a Type but no Priority/Effort.

For everything else, set both single-select issue fields.
Discover the current field and option IDs rather than trusting a
stale copy (`:owner`/`:repo` are literal too — `gh` fills them):

```sh
gh api graphql -F owner=':owner' -F name=':repo' -f query='
  query($owner:String!, $name:String!) {
    repository(owner:$owner, name:$name) {
      issueFields(first:20) { nodes {
        ... on IssueFieldSingleSelect { id
          options { id name } } } } } }'
```

**Do not add `name` beside that `id`.** The field's own `name`
needs the `read:project` scope, which the working token here has
not had (observed 2026-08-12); asking for it fails the whole
query with `INSUFFICIENT_SCOPES` and looks exactly like "this
token cannot set these fields". It can — only the label is
withheld. Identify which node is which from its **options**:
Priority has four (Urgent/High/Medium/Low), Effort three
(High/Medium/Low). The inline fragment is likewise required, not
stylistic: `issueFields` is a union, so a bare `id` on `nodes` is
a `selectionMismatch`.

A read-only cross-check that needs no extra scope, and which also
shows what an issue currently carries:

```sh
gh api repos/{owner}/{repo}/issues/<n> --jq '.issue_field_values'
```

It returns each field's name, its numeric `issue_field_id` and
the selected option — useful for confirming the write landed, and
for harvesting an option's name from an issue that already has
the value you want. Its numeric ids are **not** the GraphQL node
ids, so they cannot be pasted into the mutation.

Then, with the issue's node id
(`gh api repos/{owner}/{repo}/issues/<n> --jq .node_id`):

```sh
gh api graphql -f query='mutation($id:ID!){
  setIssueFieldValue(input:{issueId:$id, issueFields:[
    {fieldId:"<priority-field-id>",
     singleSelectOptionId:"<option-id>"},
    {fieldId:"<effort-field-id>",
     singleSelectOptionId:"<option-id>"}]})
  { issue { number } } }' -f id="<node-id>"
```

The ids here are the `IFSS_…` (field) and `IFSSO_…` (option)
node ids from the discovery query. A `NOT_FOUND` naming a global
id means one of them is an `IFSSV_…` — a *field VALUE* node id,
which is what the REST cross-check above returns and what a
half-remembered copy tends to be. The three prefixes differ by
one letter and the error does not say which kind it wanted.

Read the issue back (step 5) rather than trusting a `null`
response shape: the mutation returns the issue number on success.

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

## 4. Set the milestone, or deliberately don't

Unlike the three above, this is not something the web form would
have set — it is a triage decision, and it has its own question.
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
gh issue edit <n> --milestone "<that milestone>"
```

Read the bar off the milestone's current contents, not off the
two lines above: `gh issue list --milestone "<that milestone>"`
is the authority on what the release has actually committed to,
and a ladder restated here would rot against it.

A collector issue takes a milestone when it scopes a release
(`#663` does) — it only skips Priority and Effort.

## 5. Verify

Read the issue back and confirm all four landed:

```sh
gh api repos/{owner}/{repo}/issues/<n> \
  --jq '{type: .type.name, milestone: .milestone.title,
  fields: [.issue_field_values[]
  | {(.issue_field_name): .single_select_option.name}]}'
```
