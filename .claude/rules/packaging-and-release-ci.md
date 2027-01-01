---
paths:
  - ".github/workflows/ci.yml"
  - ".github/workflows/release.yml"
  - "scripts/resolve-packages"
  - "scripts/protect-main.sh"
  - ".github/workflows/**"
  - "scripts/warning-gate"
  - "scripts/test-halves"
  - "scripts/rerun-lost-jobs"
  - "scripts/check-automation-secrets"
  - ".claude/skills/verify-gate/SKILL.md"
  - ".coderabbit.yaml"
---

# Packaging: CI jobs, the Xcode pin and the warning ratchet

Part of [packaging-and-release.md](packaging-and-release.md),
which holds the family's shared rules and its index.

## Every workflow selects the one Xcode

**Every workflow selects the one Xcode `release.yml`'s `XCODE`
names** (`XcodePinParityTests`). The release pin follows the
toolchain the tree is developed on and may name a pre-GA build
only while the tree is developed on it; it moves to the GA build
once the runner image ships one. CI's jobs may fall back to the
image's default, and say so with a `::warning::`; `release.yml`
never falls back. The pin holds a major.minor: the build behind
the image's symlink is recorded only by `xcodebuild -version` in
the job log.

## CI

`.github/workflows/ci.yml` builds, lints, and tests on pushes to
`main` and on PRs targeting it — and on the same two events for a
long-lived release branch, which is a merge target like `main`:
**a branch PRs merge into joins both trigger lists before its
first PR**, or those PRs merge with no CI at all. The macOS jobs are gated on a `changes`
job, so a change confined to `.github/ci-ignore.txt`'s list leaves
them skipped. A red test job blocks merging. The release build is
a separate job (#532) that runs after the merge, on every push that
changes code, and never on a pull request (#4493), which reports it
as skipped; that satisfies the required check
`scripts/protect-main.sh`'s `CONTEXTS` names. **So a check only the
release build makes is owed locally before the merge**: a rule that
leans on one adds its trigger to the `verify-gate` skill, which owns
when that build is due.

**Every push keeps a concurrency group of its own.** In a shared one
GitHub cancels the waiting run when a third push arrives, and a
docs-only push would leave the code commit below it without its
release build (`CiTreeTestedWorkflowTests` ▸
`everyPushHasItsOwnGroup`).

**A macOS job carries `timeout-minutes`**, since GitHub's default
lets a hung one hold a runner for 6 h (`XcodePinParityTests` ▸
`everyJobHasATimeout`).

**Leave a lost job of ci.yml to `rerun-lost-jobs.yml`, and start no
rerun beside it before the fifth try.** GitHub gives up on a job it
finds no Mac for within 15 minutes (`actions/runner-images#15616`); once
the run is over, `scripts/rerun-lost-jobs` starts it again, up to five
tries in all, and after the fifth, or when its own run is red, it is a
person's, by `gh run rerun <id> --failed`. It acts only where every
failed job was lost: a job that failed for any other reason keeps the
run red, so never widen it to retry a test (`RerunLostJobsTests`). It
covers ci.yml alone: a tag's run, or a run of release-keys-check.yml,
can lose its Mac the same way, and whoever cuts the release starts the
lost job again by hand, before the release is published. A renamed judge
job moves the script's `JUDGE` with it. Remove the workflow, the script,
its suite and the `verify-gate` skill's bullet once GitHub has solved
the shortage (#4532).

**Each test target compiles and runs in a job of its own, and a new
test target joins one of those jobs, in ci.yml and in release.yml,
in the same change**: `swift
test --test-product` builds that target and its dependencies, so the
two targets stop building and running in series
(`CiRequiredJobTests` ▸ `everyTargetHasAJob`,
`ReleaseTestPartitionParityTests` ▸ `productsAreTheTestTargets`).
The flag is hidden in SwiftPM (read 2026-11-06), so it may go
without notice; that fails the jobs loudly, and the remedy is one
test job running the plain `swift test`, with the judge's `needs`,
`CiRequiredJobTests`, release.yml's test jobs and
`ReleaseTestPartitionParityTests` moving in the same change. **The required context is the `build-lint-test` job, a
judge over the test jobs**, so moving a job costs no ruleset edit. It
fails closed: a job the filter's answer owed must have succeeded,
since a skip reaches it looking like a pass (`CiRequiredJobTests` ▸
`judgeFailsClosed`), and a gated job that is no required context of
its own joins its `needs` and its verdict (`CiRequiredJobTests` ▸
`judgeCoversEveryGatedJob`).

**The GUI target runs as two processes at once, through
`scripts/test-halves` (#4511)**, since its tests queue on one main
actor and leave the runner's other cores idle. CI and the tag alone: a
local run stays `swift test`, which one machine shares with every other
lane. A change to how the tests are divided keeps the check that each
listed test ended in exactly one process (`ExecTestsTestHalves`). The
script starts the toolchain's own test helper, so an Xcode bump may
fail it, loudly; the remedy is taking it out of both workflows.

**Ratchet a compiler diagnostic on the DEBUG PR build, never on
the release job or the tag path (#1594).** `ci.yml`'s `Build`
step passes `-warnings-as-errors`, so a new warning reds a PR
someone is already reading; the release build and
`release.yml`'s test jobs take no ratchet, because a toolchain
bump that introduces a diagnostic would otherwise block a tag
push — a release refused over a deprecation notice. That is the
same asymmetry the rest of this section rests on: a PR is the
cheap place to fail, a release is not.

Two obligations fall out. **A diagnostic group held back is an
EXEMPTION and owes a liveness clause** — `DeprecatedDeclaration`
is downgraded only while the call it excuses still exists
(`AXHelper.swift`'s `activateIgnoringOtherApps`; `AXHelper.raise`
says what removing it takes, #496), and an exemption that outlives
its reason silently widens the hole it was cut for, the idiom
`CiPathFilterTests` ▸ `exemptionsAreLive` states. And **the ratchet itself is pinned
two-sided** — the debug step carries it, the release step must
not — since a one-sided clause passes on a workflow that
ratchets everything, which is the change this rule refuses.
`WarningRatchetWorkflowTests` holds all three for ci.yml, and
`ReleaseTestPartitionParityTests` ▸ `releaseTakesNoRatchet` the tag
path.

**The test steps pass the Build step's `-Xswiftc` arguments, the
same ones in the same order, so `Tests/` is ratcheted too
(#1596).** A difference is a test-only warning landing green, and
it rebuilds the package between the steps, since SwiftPM
recompiles when the flag set changes. `WarningRatchetWorkflowTests`
reads every test step's arguments — and the `verify-gate` skill's
local check — off the Build step's. What the ratchet does NOT
reach is worth stating once: `-Xswiftc` is swiftc's, so
`Vendor/`'s C stays clang's.

**Before changing `-driver-batch-size-limit`, compare the build's CPU
time and largest process, and put both in the PR (#4516).** Larger
batches save type checking and take more memory per process, which a
runner has little of. `scripts/test-halves` prints both for the GUI
build; the `profile-tests` skill (steps 7 and 8) says how to compare.
swiftc hides the option (`-help-hidden`, read 2026-12-31): if a
toolchain drops it, every ratcheted step stops with an unknown
argument, and the pair goes from ci.yml and the `verify-gate` check
together. Keep it out of release.yml, so that cannot fail a tag already
pushed; the next cut still waits for a green ci.yml.

**A workflow runs other people's code only at a commit, with a
token it states (#4011).** Pin every `uses:` to the full commit SHA
with its `# vX.Y.Z` beside it, resolved from the action's own
repository; a tag can be moved by whoever holds that repository, and
Dependabot bumps the pair. Give each workflow or each of its jobs a
`permissions:` block. A checkout sets `persist-credentials: false`
unless a later step pushes, and then it names the `token:` or
`ssh-key:` it pushes with. `WorkflowSupplyChainTests` holds the
shapes; that a SHA is the version its comment names, and that a
checkout keeping a credential really pushes, is review's.

**Every macOS job resolves through `scripts/resolve-packages`,
right after `Select Xcode` and before any step that would resolve
on its own (#3591).** A fresh VM clones every dependency, and
github.com sometimes refuses an anonymous clone; the script
retries once after clearing the clones (the user-global cache
only under `CI=true`), and resolves only from
`Package.resolved`, so a stale or broken pin still fails both
attempts. A new macOS job takes the step, and no job spells the
resolve or the retry itself (`ResolvePackagesWiringTests`;
`ResolvePackagesTests` holds the retry).

**Every ratcheted step runs through `scripts/warning-gate`
(#1780).** `-warnings-as-errors` cannot promote an isolation a
type inherits from an SDK class (`NSView`): it stays a warning
and lands green. The gate fails on any `.swift` warning left in
the output outside the groups the wrapped command itself
downgrades with `-Wwarning`, so the exemption is never a second
list. It matches only after cutting SwiftPM's `[N / M]` progress
marker, which rejoins a diagnostic the marker split (#3299); the
cut takes the marker and its newline, never joining a line onto a
diagnostic's head
(`WarningGateTests` ▸ `lookAlikeMarkerKeepsItsWarning`).
`WarningGateTests` holds the behaviour and the wiring, and
the release step refuses the gate as it refuses the flag
(`WarningRatchetWorkflowTests` ▸ `releaseStepIsExempt`).

**A workflow's own secret lives in the `automation` environment alone
and is read only by a job that names it** (`AutomationSecretsTests`).
Never keep it as a repository secret too: any branch can read that one,
and it hides a value missing from the environment. `automation` admits
`main` and `v*` tags, matched against `GITHUB_REF`: a `pull_request` job
is refused, while `pull_request_target` and `issue_comment` run as
`main` whatever the PR's base or fork. Give it no reviewer and no wait
timer: the required CLA check runs in it. The signing keys stay in
`release`, which no other job enters.
Declare such a secret on the job or the step, never in a workflow-level
`env:`. The owner enters and deletes the values.

**After one changes, run `gh workflow run automation-secrets-check.yml`
on `main`**: it tries each for the access it needs, publishes nothing
and rebuilds the site once. Also list the names with `gh api
repos/{owner}/{repo}/environments/automation/secrets --jq
'.secrets[].name'`, since a job cannot tell which copy it got. A new
secret joins that check in the same change. A release event runs the
workflow as it stood at the tag, so a tag cut before its workflows named
the environment reads no secret: dispatch them on `main`, never "Re-run"
them.

## The CodeRabbit app only comments

**Keep every write but a comment switched off in `.coderabbit.yaml`**
(owner, 2027-01-01): approvals and requests for changes, checks and
commit statuses, labels and reviewers, a pull request's title and
description, commits, pull requests, and planning or enriching issues.
Turning any of that on is the owner's word. It reviews every pull
request but a bot's once, when it opens, drafts included, so a bot that
opens ours joins `ignore_usernames`; AGENTS.md §3 says when to ask for
another. Check a changed key against the schema the file names, and
write each "off" out: a missing key takes its default, and many are on
(read 2027-01-01). A mention can still ask it for a review or a new issue:
`chat.allow_non_org_members` stays on, so that a contributor can
question a finding, and no key turns off issue creation alone.

**The file is a setting, not a lock.** CodeRabbit takes it from the
default branch, as its first review here named ("Source mode: Default
branch", KiwiCanopy/KiwiDesk#4601, 2027-01-01), so a change to it
counts once it has landed. That choice sits in the app's own settings,
outside this repository. The app holds write access to code, pull requests and workflows,
so GitHub's own settings hold it: `main` takes a push or a merge only
from `scripts/protect-main.sh`'s `MERGERS` (`ProtectMainTests`), and
the tag ruleset refuses its `v*` tag. **No app and no other account
joins `MERGERS`, the tag ruleset's bypass or an environment without the
owner's word.** One way in stays open: a pull request already armed
merges what an app with write access then pushes to its branch, so arm
only a finished one. Its open threads hold a merge back, since `main`
requires conversations to be resolved.
