---
paths:
  - ".github/workflows/app-font.yml"
  - ".github/workflows/changelog.yml"
  - "scripts/protect-main.sh"
  - "scripts/app-font-diff"
  - "scripts/update-app-font.sh"
  - "Sources/KiwiDeskCore/Bar/AppFont*.swift"
  - ".github/workflows/ci.yml"
---

# Packaging: workflows that open PRs

Part of [packaging-and-release.md](packaging-and-release.md),
which holds the family's shared rules and its index.

## A workflow that changes the tree opens a PR

**A workflow that changes the tree opens a PR; it never writes to
`main`.** `.github/workflows/app-font.yml` watches the vendored
SketchyBar App Font weekly and is the shape to copy for any later
**watcher** — something that polls an upstream nobody here
controls. The Sparkle appcast is deliberately NOT one: it is
generated from this repo's own published releases, on the
`release: published` event, so it lives beside the notes it
shares a corpus with in `changelog.yml` rather than in a poller
of its own. What it does inherit is this rule's first clause —
run the gate before the PR exists, because a PR opened with
`GITHUB_TOKEN` fires no workflows, so `changelog.yml` runs the
site build AND `check-site-tokens.py` itself. Three obligations, all
enforced by `AppFontWorkflowTests`: it **calls the developer
script** rather than re-implementing the vendoring inline, because
only the hand-run path is ever exercised outside the cron; it
**gates the macOS job on a cheap `ubuntu-latest` check**, the same
trade `ci.yml` makes; and it **opens its PR with the sync PAT and,
only on the `GITHUB_TOKEN` fallback, runs the gate before the PR
exists**. The PAT (`RELEASE_SYNC_TOKEN`, the token below) fires
`pull_request`, so `ci.yml` and `cla.yml` report on the PR with no
"Approve and run" and `ci.yml` is the gate; a PR opened with
`GITHUB_TOKEN` fires nothing, so there the workflow run log is the
only proof the drop was ever built. The PAT reaches the PR step
alone — the checkout persists no credential, so the vendoring
script and the build never hold it.

**A fourth: the app-font PR states whether it needs the owner's
look, and that verdict is computed per app name.** The bar reaches
a ligature only through `AppFontGlyphMap.ligature(for:)`, so
`scripts/app-font-diff` resolves every name both drops can tell
apart the same way — exact first, then the longest `*` prefix — and
compares the glyph each draws through the font's `liga` lookup. A
drop in which every app draws the identical glyph is labelled
`app-font: additions only` and may land on green; any other lists
exactly the apps whose glyph moved. Only an explicit `false`
labels, and a failed diff opens the PR saying so, unlabelled. The
diff step holds `github.token` alone and pins fontTools
(`AppFontDiffWorkflowTests`). A change to the name resolution moves
`AppFontGlyphMap` and the script together, and
`AppFontDiffScriptTests` holds the two equal and the verdict on
the shapes that would pass as additions; the `APPM` schema moves
the decoder, `update-app-font.sh`'s sanity check and the script
together.

**A workflow-opened PR gets its CI started for it, and one it
expects to merge itself gets armed too.** Running the gate before
the PR exists proves the change; it does not get the PR merged.
Branch protection requires the contexts `scripts/protect-main.sh`
lists, and a PR opened with `GITHUB_TOKEN`
fires no `pull_request`, so none of them ever reports and the PR
sits BLOCKED — the release path hit that
at v1.1.1, and every release before #1154 needed a human between
publishing and the feed going live. So the workflow starts
`ci.yml` itself, through `workflow_dispatch`, which is the one
event a `GITHUB_TOKEN` may still create (observed 2026-08-31
against this repo), and arms auto-merge beside it.

**That fixed one gate of three, and the other two are what a
release actually strands on.** v1.1.2's #1191 cleared the
dispatch and stranded anyway: two further suites sat
`action_required` with zero runs — GitHub's "Approve and run"
gate, applied to the bot's own PR — and once approved, the
auto-merge the bot had armed was never taken by the merge
queue `main` carried at the time, which took the same PR
immediately when a person enqueued it. Both are the
actions-can't-trigger-actions family
one step further along, and neither is reachable from a
workflow file.

**So the token is the fix, and the job threads ONE of it**
(`SYNC_TOKEN`, read by the checkout that pushes, by every `gh`
step, and so by the PR and the arming alike). A real actor's
token fires `pull_request` normally, is not held for approval,
and arms an auto-merge GitHub honours, while its account is one of
`scripts/protect-main.sh`'s `MERGERS`, whom alone `main` lets merge
besides an administrator:
after the token or that list changes, run
`automation-secrets-check.yml`, which compares the two. It **falls
back** to
`github.token`, because a repository without the secret must
still open the PR it opens today — and on that path the
dispatch is what makes the PR reportable, so the dispatch
**stands down when the token is the PAT**: left unconditional it
would put two suites reporting the same required contexts on
one head, a race over which verdict lands. **The fallback
delivers less since the CLA check (#1521):** a `github.token` PR
fires no `pull_request_target` either, and `cla.yml` cannot be
dispatched — the action needs a PR event — so on that path the
sync PR sits blocked on "CLA" and "Build site" until a human pushes
any commit to its branch, the remedy `app-font.yml`'s fallback PR still
states, and the owner then merges it, since the bot is no `MERGERS`
account.
On the PAT path "CLA" passes: the PR's author is the owner, signed
once, and the `github-actions[bot]` commit author is on the
allowlist. The sync PR also waits on `Build site` there, whose
checks reach further than the workflow's own pre-PR build, and that
is ruled: a red holds the feed back rather than shipping past the
gate, so **a red on the sync PR is a release problem to read, not a
check to wait out**.

**The dispatch and the arming are owed to a PR nobody is
watching land, and that is the scope.** The release path is unwatched by
construction — publish, and the feed waits on the sync PR — so
it owes both. `app-font.yml`'s PR is the other shape: the
orchestrator lands it, and the workflow never merges it or arms a
merge; with the PAT its CI starts on the PR's own event, and
only its fallback leaves the start to its reviewer. That is a
scope line, not an argument that it is fine: the two halves are
separable, and a workflow-opened PR that acquires an unwatched landing owes
the dispatch on the day it does.

**The dispatch is filtered, and that buys the PR leg only.** It
passes `filter_paths`, asking that run to apply
`.github/ci-ignore.txt` the way the `pull_request` it stands in
for would — so a `site/**`-only sync reports both contexts in under
a minute instead of paying a full macOS build
before it can land. (The `merge_group` leg went with the queue
on 2026-09-14; `main` requires an up-to-date branch instead, so
the PR run IS the run on the merged result.) The dispatch applies
that list alone, never `scripts/ci-release-only`, so a sweep holding
docs pages runs everything there. The button's
default stays OFF for a
different reason again — it is the manual override for a WRONG
entry on that list (#661), and an override that re-read the list
would be no override.

`ReleaseSyncTriggerTests` holds the dispatch and the arming and
`ReleaseSyncTokenTests` the token, each scoped through
`workflowSource`/`workflowStep` rather than a reader of its own,
and reads every input name off the dispatching side to require
it of the accepting one. That parity is worth having even though
a one-sided rename is not silent: the dispatch API refuses an
undeclared input outright (`422 Unexpected inputs provided`,
observed 2026-08-31), so the failure lands on the release run —
after publishing, with the feed waiting — and the guard moves it
to PR time. It states in its own doc comment what it cannot see:
whether GitHub takes an auto-merge a bot armed is answered only
by a real release.
