---
paths:
  - "scripts/release.sh"
  - "scripts/ci-passed"
  - "scripts/bump-version.sh"
  - ".github/workflows/release.yml"
  - ".github/workflows/ci.yml"
  - "Sources/KiwiDeskCore/App/KiwiDeskVersion*.swift"
  - ".claude/skills/verify-gate/SKILL.md"
  - "scripts/build-app.sh"
  - "scripts/check-release-keys"
  - ".github/workflows/release-keys-check.yml"
  - "scripts/changelog-sync"
  - "scripts/discord-announce"
  - "scripts/check-site-tokens.py"
---

# Packaging: cutting a release

Part of [packaging-and-release.md](packaging-and-release.md),
which holds the family's shared rules and its index.

## Cutting a release (#32)

**Before phase A of a MINOR or MAJOR release, profile the test run
against the previous release's baseline** (owner ruling
2026-10-01, #1868 ▸ Ruling) through the `profile-tests` skill — on
demand otherwise, never on a schedule. A regression its step 5
names is the release's to explain before the cut, since the next
one will not remember which commit did it. A patch release skips
it. The baseline is the owner's machine's and
lives privately in `plan/`, so the obligation is the owner's
session's; a contributor's PR owes none of it.

**Cut every release with `scripts/release.sh <version>`.** The
git tag and `KiwiDeskVersion.semantic` are two hand-written copies
of one number, and that script stamps the constant *before*
creating the tag so the two cannot disagree. A tag pushed by hand
ships a binary whose `--version` names a release it is not —
nothing about the artifact looks wrong, and the mistake is only
legible to someone who already knows the real answer. The "Verify
the tag matches the binary" step in
`.github/workflows/release.yml` is the guard; it costs a re-tag
when it fires, against a mislabelled download when it does not
exist.

**`release.sh` must never push `main`; the stamp gets there
through a PR and the tag is cut on a second run.**
`ReleasePushSeamTests` holds the first half. `scripts/protect-main.sh`
applied #487's ruleset with `enforce_admins` TRUE — observed
2026-08-18 refusing a release push with `GH006: Protected branch
update failed` — so nothing pushes `main` directly and no one,
the owner included, can bypass that. `release.sh`
therefore runs twice on the same command: phase A stamps, gates,
commits onto `chore/stamp-<version>`, pushes that branch and
opens its PR; phase B, on a synced `main` after the merge, gates
again and pushes **only** the tag. It never attempts a push of
`main` at all.

Write the two phases as one script rather than two, and let it
pick the phase from whether the stamp changed anything — asked of
`git`, never by re-reading `KiwiDeskVersion.swift`, which
`bump-version.sh` is the one owner of. The reason this is a rule
and not a convenience: the stamps for 0.9.1, 0.9.5 and 0.9.6 each
reached `main` on a branch opened *by hand* after the script had
already failed at its push, three releases in a row rescuing the
same failure from memory. A release procedure that is only
correct when the operator remembers to deviate from it is the
thing being fixed here.

**The gate takes CI's word for the suite, and only
`scripts/ci-passed` says what that word is (#4101).** On a pass
`release.sh` runs `swift build` and the lint locally, after the
stamp, since the stamped tree itself has met no CI. The script
reads the suite jobs' own results: the run's conclusion and the
required `Build, Lint & Test` check are both green when the filter
skipped every macOS job. A skip counts only by the mark it left, a
step of the `changes` job: ignored paths pass the question to the
parent, and a tree its pull request passed (#4012) is asked about on
that pull request again, for the suite alone: the release build
counts only from `main`'s own run (#4493, `CiTreeTestedTests` ▸
`releaseBuildIsMainsOwn`). **A new reason for a push to `main` to skip
the suite gets its own mark, and `ci-passed` learns it in the same
change**; a skip without a known one refuses the cut, as do red,
cancelled, unfinished and missing. Only GitHub not answering falls back to the whole local gate, so never turn a
refusal into that exit. A job `ci.yml` gates on the filter joins
the script's `SUITE` in the same change (`CiPassedTests` ▸
`requiredJobsAreCis`; `ReleaseCutTests` runs both phases on a
scratch repository).

**Phase B skips its gate only on an exact tree match, and fails
closed.** Phase A records `HEAD^{tree}` once its gate passed and
phase B compares against it; on a mismatch phase B runs the same
gate, CI's answer included, on its own HEAD.

Key the skip on the tree hash and nothing weaker. A version
match or a timestamp would skip on a tree nothing had verified; a
squash merge of only the stamp
reproduces phase A's tree exactly, and any other commit landing
between changes the hash so the gate runs. Write no record on a
`--skip-verify` run — it attests to nothing — and treat a
missing, empty or unreadable record as "run the gate".
`ReleaseGateSkipTests` holds that shape, `ReleaseCutTests` what
both phases then do.

**A version is three integers — no prerelease suffix.** `0.9.0-rc1`
is valid SemVer and cannot be a `CFBundleVersion`, which takes 1-3
dot-separated integers and nothing else. Both `bump-version.sh`
and `build-app.sh` enforce a shape, and the *narrower* one has to
run first: the packager only sees the version after
`scripts/release.sh` has pushed the tag, and a fetched tag cannot
be withdrawn. So widening what `bump-version.sh` accepts, without
widening what `build-app.sh` can package, buys a release that
fails on the far side of the one irreversible step.
`ScriptStampTests` holds the accepted shape.

**Its verification gate has two ship-grade copies, and a change to
what either copies updates it.** They are the copies where running a
*stale* gate ships an artifact. `scripts/release.sh` mirrors the
`verify-gate` skill, which AGENTS.md §3 gives the procedure: the
skill's single run, its tests and release build left to CI's jobs
when `ci-passed` vouches for them, pinned to `SKILL.md` by
`VerifyGateParityTests`, which derives the command list from it.
`release.yml` mirrors ci.yml's test split: it re-runs the gate
against a pushed tag — the copy that catches a tag pushed by hand,
which never met the script's (#487; branch protection cannot see
tags, so the workflow is the only gate such a tag passes) — as a
hand copy of ci.yml's parallel split (#3108): a `gate` job for the
cheap refusals, one test job per test product with both its
`ExecTests` partitions, the skill's other fast-loop steps in a test
job, and the release job `needs:` the gate and every test job,
unconditionally. `ReleaseTestPartitionParityTests` holds those
shapes, the partitions to ci.yml's and the products to
`Package.swift` — partitions only, never flags, so the ratchet
difference ([packaging-and-release-ci.md](packaging-and-release-ci.md))
stays legal — and refuses the ratchet on the tag path. Keep it a
copy: a `workflow_call` share renames ci.yml's required checks to
"caller / job", and the two must differ (strict Xcode, no ratchet,
the vetted SHA, no `changes` filter). Extend those suites before
shipping a further copy, and at a *third* ship-grade copy weigh one
sealed verify script every copy calls over another scanner (the same
past-two-mirrors escalation parity-tests.md applies to field lists).

The tag's test jobs carry one named exemption: no `swift build -c
release`. The obligation it leans on — **the release job must keep
a `-c release` compile ahead of any submission or draft**; today
that is `build-app.sh`'s first act — is what lets the pipeline
still refuse a tree that cannot build release without paying the
same compile twice in sequence.

**A job downstream of `gate` checks out
`needs.gate.outputs.sha`, never a ref name.** A tag name is
re-resolved against the remote at each job's own start, so by
name a single-job re-run — or a tag deleted and re-pushed
mid-run — hands the job a tree the gate never saw. The release
job's checkout comment carries the full argument, and its
assertion that the checkout resolved the pin is what refuses a
run whose pin broke; a future publish job (a tap bump, a Sparkle
appcast) copies its shape, not ci.yml's `github.ref` template.

**Stamp the commit at build time; never check one in.** A commit
cannot contain its own SHA, so a bump made while the release
commit is still being written can only name that commit's
*parent* — which is what shipped until #32, reliably off by one
and wrong in the direction that looks right. `bump-version.sh`
therefore writes `"unknown"`, and `--stamp-commit` writes the real
one from the workflow, where HEAD *is* the tagged commit. Anything
needing that stamp calls the script: a second `sed` over
`KiwiDeskVersion.swift` would be a second owner of the file's
shape.

**Prove the `release` environment's signing keys with `gh workflow run
release-keys-check.yml` on `main`**, after changing one and before the
first tag that relies on them. The check tries each value for real and
publishes nothing. A job cannot tell an environment's value from a
repository secret of the same name, and the environment's wins, so also
list the six names with `gh api
repos/{owner}/{repo}/environments/release/secrets --jq
'.secrets[].name'`. A new job that reads a signing key runs in that
environment (`WorkflowSupplyChainTests` ▸
`signingKeysNeedTheEnvironment`).

**An agent never handles a signing key, never changes the `release`
environment and never publishes a draft without the owner's word.** The
environment admits `v*` tags and `main` alone, and asks for no approval
(owner, 2026-12-31): the draft is the safeguard, since nothing reaches a
user before the owner publishes it. release.yml therefore refuses a tag
whose release is published (`PublishedReleaseStaysTests`).

**The owner deletes the repository's copies of the six values only once
a release was signed from the environment and an installed copy took its
update.** Until then they hide a value missing from the environment, and
any branch can read them. In this order: list the six names before that
release and again before deleting, let the owner confirm an original of
each value outside GitHub, which never shows one again, delete, then run
release-keys-check.yml once more: only that run proves the environment
alone. From then on never "Re-run" a tag cut before release.yml named
the environment, which GitHub allows for 30 days: it would find no key,
build unsigned and replace the published assets. Such a tag is not
rebuilt; cut a patch release.

**Signing credentials are optional in a fork and required in this
repository**, where a missing one stops the run
(`ReleaseKeysRequiredTests`). Absent a certificate a fork's run falls
through to the same ad-hoc branch a contributor's machine takes, so the
pipeline can be exercised before any credential exists — and the
artifact it produces says `-unnotarized` in its own filename rather than
relying on a log line. As of 2026-07 GitHub does not expose `secrets` to
a step-level `if`, so their presence is lifted into a step output first;
a future gate on a new credential extends that step rather than reaching
for `secrets` in a condition that silently reads empty.

**A release's image goes in before the cut**: put the square
image at `site/public/releases/<version>.png` on `main` before
`release.sh` phase A. Both phases refuse to cut without it, and a
release that goes without an image says so with `--no-image`
(`ReleaseImageCutTests` ▸ `cutRefusesWithoutImage`): a sync run
before the image lands posts to Discord without it, and that post
cannot be edited. A patch cut normally passes `--no-image` in both
phases. For a minor or major release the flag is the owner's call:
an agent that meets the refusal asks, and never adds the flag
itself. `release.yml` then opens the draft with
`changelog-sync --image-line`'s line, the sync writes the entry's
`image` from the tree it checks out, and `discord-announce` posts
it; the feed never carries it (`ReleaseImageTests`,
`scripts/check-site-tokens.py` ▸ `check_release_images`). The
ruling is `docs/design-decisions.md` ▸ *A release carries at most
one image*.
