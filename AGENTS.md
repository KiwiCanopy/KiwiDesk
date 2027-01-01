# KiwiDesk — Agent & Contributor Guidelines

Binding rules for human developers and AI agents working on this
repository. Read this file before modifying any code. Every agent
(Claude Code, Cursor, Codex) and human reads it directly.

## How this file is organized

This file is the **hub**: the project shape, the rules that apply
everywhere, and an index of the subsystem guardrails (§5). The
guardrails live in [`.claude/rules/*.md`](.claude/rules/), one file
per subsystem, or one index file and a sibling per topic. Each rule
file is canonical for its subsystem or topic; where
it and this file disagree, the rule file wins and this file is the
thing to fix. Claude Code loads a rule file when you touch a path
its `paths:` glob matches; every other reader follows the §5 links.

The five guardrails at the top of §5 are repeated in short form
from their rule files, because they destroy something before a
rule file would ever load.

Two shelves, don't confuse them:

- **`docs/`** — the product: Lua reference, user guide, CLI,
  design decisions, accepted limitations. Ships to users through
  the site.
- **`.claude/rules/`** — the workshop: engineering guardrails for
  whoever changes the code.

---

## 1. Project Overview

KiwiDesk is a tiling window manager for macOS (Swift, SwiftUI,
Lua). It manages windows in a **flat, one-dimensional array per
space** — never in hierarchical trees. Layout algorithms are pure
functions over that array. The Swift core stays strictly separated
from the SwiftUI GUI and the Lua VM; Core calls the OS layer
(private APIs and AX).

Module layout (SwiftPM targets):

| Target | Path | Responsibility |
|---|---|---|
| `KiwiDeskCore` | `Sources/KiwiDeskCore` | State, events, OS bridge |
| `KiwiDesk` | `Sources/KiwiDesk` | Executable, menu bar, GUI |
| `KiwiDeskCoreTests` | `Tests/KiwiDeskCoreTests` | Unit tests |
| `KiwiDeskGuiTests` | `Tests/KiwiDeskGuiTests` | GUI tests, plus the source-scanning parity guards (`SourceScan`) — which scan **both** trees, so a `KiwiDeskCore` invariant may be guarded from here |

Subsystem map (`Sources/KiwiDeskCore/*`) — directory-level, not a
file list; grep within a subsystem for specifics:

| Dir | Responsibility |
|---|---|
| `State` | Flat `[WindowID]`-per-space window state |
| `Tiling` | Placing windows from state into layouts |
| `Layouts` | Pure layout algorithms over the flat array |
| `Commands` | Command dispatch (the `set_*` verbs), plus the z-order raise machinery every command path shares (`ZOrderDrain` and its policy) |
| `Config` | Decoding the Lua/profile config into settings |
| `Profiles` | Profile JSON load/save & defaults |
| `Appearance` | Color palettes (bundled + user, one-shot apply) |
| `Lua` | Lua VM bridge, watchdog, registry refs |
| `AX` | Accessibility bridge & `AXObserver` callbacks |
| `OS` | Private SkyLight/CGS symbols via `dlsym`, AX fallback |
| `Keys` | Carbon hotkey registration |
| `Events` | Event listening / mouse drag taps |
| `Tabs` | Native-tab reconciliation (`windowRekeyed` coalescing) |
| `Animation` | Per-monitor `DisplayLink` animation |
| `IPC` | CLI / external command IPC |
| `Bar` | KiwiShelf: one panel per display carrying the App Bar & Space Bar sections |
| `Borders` | Focus & sticky overlays (rings, sticky marks) |
| `Vision` | KiwiVision: a dim plate per screen below the focus (#2103) |
| `Clipboard` | Clipboard history: the sealed store and its key (#4167) |
| `Power` | Power / display-state handling |
| `Permissions` | AX / permission prompts |
| `Localization` | `L()` string routing & locale catalogs |
| `App` | Core bootstrap & wiring |
| `Models` | Shared value types |
| `Service` | Long-running service glue |
| `Resources` | Bundled assets (locales, vendored app font, palettes) (assets, not code) |

The GUI lives in `Sources/KiwiDesk` — layout conventions in
[`.claude/rules/gui.md`](.claude/rules/gui.md).

This table is the *where*. For the *how* — end-to-end pipelines
(event→placement, command dispatch, config resolve, animation)
traced at directory altitude — see **`docs/architecture.md`**.

## 2. Code Rules

1. **File size:** target **100–250 lines** per Swift file. Hard
   ceiling **350** (only for cohesive, performance-critical
   logic). Split before you cross it.
2. **Line length:** max **79 characters**. Enforced by the
   pre-commit hook and CI (`scripts/lint.sh`).
3. **Single Responsibility:** one class/struct = one job (event
   listening, layout math, IPC — never mixed).
4. **DRY vs. readability:** extract shared helpers (`AXHelper`,
   `GeometryUtils`) instead of duplicating, but prefer a small,
   readable duplication over a deep protocol hierarchy or heavy
   generics. Keep code flat.
5. **Formatting:** `swift format` with the repo's `.swift-format`
   owns style; `scripts/lint.sh` adds the §2.1 and §2.2 limits.
   Linting is its own step, not a build plugin (`Package.swift`
   says why). Run `scripts/lint.sh` before committing — its
   **exit code** decides, not its warnings.
6. **Concurrency:** AppKit/AX interaction is `@MainActor`. Pure
   state and layout code stays actor-free and unit-testable.
7. **GUI north-star — simplicity, intuitiveness, Apple-native
   feeling, in that order**, approachable by default and powerful
   on demand through Lua. The principle, its corollaries and the
   settled conventions are in
   [`.claude/rules/gui.md`](.claude/rules/gui.md).
8. **Comments: state the constraint, cite the ruling, stop.**
   A comment carries only what the code cannot show — a
   non-obvious invariant, a platform trap, the why behind a
   choice that looks wrong. Budget: 1–3 lines plus the issue
   ref (`#NNN`); the argument lives in the issue, the owning rule
   file or `docs/design-decisions.md`. A docstring states the
   contract — what it does, units, threading, ownership. Never
   write how the code got here, rejected alternatives, what the
   next line visibly does, or justification aimed at a reviewer.
   Exception: a docstring a rule file or guard names as a
   canonical home (a census like `OwnWindowTiling`'s doc, a
   number-pin's retuning argument) keeps the length its job needs.

## 3. Workflow

1. **Refine:** read the relevant code, the owning rule file and the
   issue's `### Ruling` before proposing changes; clarify
   ambiguities first.
2. **Plan:** for features and major fixes, write a short plan
   (files to change, API surface, tests) before implementing.
3. **Act:** implement step by step; keep commits focused.
4. **Verify:** run the **`verify-gate` skill**
   ([`.claude/skills/verify-gate`](.claude/skills/verify-gate/SKILL.md))
   — `swift build`, the tests the change earns, `scripts/lint.sh`,
   the warning ratchet, and the release build when the change
   touches concurrency, `Sendable` or `#if DEBUG` code. That skill
   owns which gate a change earns, what to run, in what order, and
   when CI's full suite substitutes for a local run.
5. **Document:** a user-visible behavior change updates the
   matching doc in the same change set — code and docs never
   describe different behavior — and unshipped behavior carries
   `:::unreleased`. A user-facing page states only what the GUI
   cannot, once, and a new setting gains a guide section only when
   the owner asks (#1395). Which doc owns what:
   [`.claude/rules/docs.md`](.claude/rules/docs.md) and
   [`.claude/rules/site.md`](.claude/rules/site.md).
6. **Review:** once a change is verified and committed, run the
   **`review-change` skill**
   ([`.claude/skills/review-change`](.claude/skills/review-change/SKILL.md))
   — `code-reviewer` and `architect-reviewer` on the diff since the
   last review point, plus the specialist lanes the diff opens —
   and address or consciously dismiss every finding before opening
   the PR. That skill owns the sequencing (parallel first round,
   which lanes a diff earns, re-review of a fix batch) and agent
   reuse. **Every change touching `Sources/` or `Tests/` runs it,
   however mechanical** — a rename's prose is exactly what the
   compiler and the suites cannot see. A change skipping review
   says so, and why, in the PR's *Notes for Reviewer*.

### Branching & Pull Requests

Branch from `main` as `<type>/<kebab-description>`, the type a
Conventional Commit type (`feat/scrolling-snap-mode`). One focused
change per branch; separate refactors from features. The one
exception is a polish bundle (owner, 2026-10-25): small, Low-effort
cosmetic items may share one `fix/polish-…` branch and PR, one
commit per item, each item its own issue closed by that PR; an item
of Medium or High effort, one carrying a migration or one with an
open ruling keeps its own branch.

**Every PR body is the [PR template](.github/pull_request_template.md),
rendered in full** — `gh pr create --body-file` starts blank, so an
agent fills each section itself: *Related Issue(s)* names the issue
(`Closes #123`, never inside backticks, or `Related to #123`) or
says why there is none; the checklist is ticked honestly, an
unticked box carrying its reason; *How I verified* says what ran.
A first PR from an account signs the [CLA](CLA.md) — the bot asks,
CONTRIBUTING.md ▸ *Licensing Your Contribution* says how, and
`scripts/protect-main.sh` requires the check on `main` (#1521).

**Merge only from an up-to-date branch** (owner ruling 2026-09-14,
retiring the 2026-08-30 merge queue): bring the branch onto current
`main` (`git rebase origin/main` or a merge from it), let CI go
green on that head, then squash-merge (`gh pr merge <n> --squash`,
or `--auto` to land it the moment CI reports). Never merge
directly. Rebase immediately before a PR's first push, and push a
finished lane, not its work in progress; a fix for a red is pushed
as usual. Whoever lands a PR runs `gh pr update-branch` only while
its `mergeStateStatus` reads `BEHIND`, never on a branch already
up to date.

**CodeRabbit reviews a PR once, when it opens, draft or not** (owner,
2027-01-01). Comment `@coderabbitai review` only after a later push
that is a big code change, not after every push and never for a merge
of `main`, since each review counts against an hourly limit. Its
comments are advice: fix a real defect, answer anything else with a
one-line reason, and resolve every thread, since an open one blocks the
merge. It replaces no lane of `review-change`, and a PR never waits for
a review it skipped.

**File issues through the `file-issue` skill**
([.claude/skills/file-issue](.claude/skills/file-issue/SKILL.md)).
`gh issue create` skips the templates, whose fields are the
questions a maintainer triages on, so the skill reproduces them, and
`scripts/file-issue` sets the Type, Priority, Effort and milestone. Never
apply the retired `bug` / `enhancement` / `documentation` / `feat`
labels.

### Commit messages (Angular / Conventional Commits)

`type(scope): subject` — imperative, lower-case, no trailing
period. Optional body explains the why, wrapped at 72 columns.

- Types: `feat`, `fix`, `perf`, `refactor`, `docs`, `test`,
  `build`, `ci`, `chore`.
- Scope is the touched area (`animation`, `tiling`, `layout`,
  `commands`, `lua`, `ax`, `profiles`, `docs`); omit when the
  change is repo-wide.
- Examples: `feat(layout): add track.set_wrap_focus`,
  `fix(tiling): defer z-order restore until animations settle`.

## 4. Tooling

Shared automation lives in `/scripts/`, never in dot-folders.

- `./scripts/install-hooks.sh` once per clone. The `pre-commit`
  hook lints staged Swift, runs the locale checks, and refuses a
  commit while HEAD is `main` (override with
  `KIWIDESK_ALLOW_MAIN_COMMIT=1`, never `--no-verify`).
- `scripts/gate-lock <cmd…>` runs a heavy gate step in the one
  machine-wide gate slot, at low priority; `scripts/gate-hook` is
  the `PreToolUse` hook that applies it to every agent's
  `swift build` / `swift test`. A human types the prefix.
  On low disk it first runs `scripts/prune-builds`, which clears
  idle worktrees' `.build` (a dry run by hand; `--apply` deletes).
  Every run clears the build tools' old, empty
  `TemporaryDirectory.*` folders through `scripts/prune-tmpdir`.
- `./scripts/build-app.sh` packages, signs and optionally
  notarizes the `.app` (#89).
- `./scripts/release.sh <version>` runs **twice**: first it stamps
  the version, runs the gate and opens a `chore/stamp-<version>`
  PR; then, on a synced `main` after that PR merges, it cuts and
  pushes the tag, which fires `.github/workflows/release.yml`.
  Both scripts are
  [packaging-and-release.md](.claude/rules/packaging-and-release.md)'s.
- CI (`.github/workflows/ci.yml`) builds, lints and tests every PR
  and push to `main` or a release branch; a red build blocks the
  merge. A change confined to `.github/ci-ignore.txt`'s list skips
  the macOS jobs, and adding to that list needs
  packaging-and-release-ci-filters.md, since the suite is not the
  only reader of a path. A push to `main` whose own pull request
  passed that exact tree skips the test jobs (#4012); the release
  build runs on `main` alone, never on a PR (#4493).
- `scripts/mutate <spec.json>` proves guards red, counting only a
  test that failed (#4127): commit first, it refuses a tree that
  differs from HEAD and restores every mutated file from its own
  bytes ([tests-guards.md](.claude/rules/tests-guards.md)).
- `./scripts/sync-agents.sh` regenerates the Codex mirror of
  `.claude/agents/` (`--check` fails when it is stale;
  [subagents.md](.claude/rules/subagents.md)).
- Optional per developer: Node `>= 18`, which only
  `scripts/sparkle-public-key.js` needs, and skill installs, which
  land in the ignored `.agents/skills/`.

### Subagent delegation (AI agents)

Spin subagents off proactively where the payoff is clear — no need
to wait to be asked. A subagent starts with no conversation
context, so delegate work that needs none: the review round a
finished change owes (`code-reviewer`, `architect-reviewer` and the
lanes `review-change` opens), proving a new guard reds
(`guard-prover`), and broad searches where only the conclusion
matters. Stay inline for small, sequential or context-dependent
work, including implementation: a cold agent re-deriving what the
session already knows costs more than it saves. The roster is in
[subagents.md](.claude/rules/subagents.md).

**An open question goes to the agent that owns its kind before it
goes to the owner** (owner, 2026-12-19, #4074). When the work
raises a choice no ruling settles — an issue's `### Ruling`,
`docs/design-decisions.md`, a rule file — ask the specialist
first: `architect-reviewer` for API shape, seams and technical
alternatives, `ui-designer` for a Settings layout or control,
`copywriter` for pitch copy, `localization-auditor` for catalog
wording, `docs-steward` for which doc owns a fact. Take its pick
and record it in the issue body as `### Ruling`, naming the agent.
Bring the owner only a real direction choice — what users get, or
an option it closes for good — or agents that disagree, as one
question carrying the pick and the runner-up. Filing, publishing
and anything public still wait for the owner's word.

## 5. Guardrails

These apply everywhere, whatever you touch:

- **Rename code freely; a stored VALUE needs a crossing.**
  Command names, Lua/CLI verbs and event names take no aliases or
  deprecation layers — save `kiwidesk mcp`'s verb and server name
  (`MCPInvocationContractTests`). A rename that changes a stored
  value or key owes a one-shot `ConfigMigration` step reaching
  every reader of that file shape (`ConfigMigrationRoutingTests`),
  never a lenient decoder: decoders stay strict, and one unreadable
  value costs the whole file (`ConfigMigrationTests`,
  [profiles-migrations.md](.claude/rules/profiles-migrations.md)).
- **Windows live in a flat `[WindowID]` array per space.** Never
  introduce tree or container structures into state or layout.
- **Never disable SIP, or ask a user to.** Every private fast
  path has a public-API fallback.
- **Never `Bundle.module` in code that runs from the `.app`** —
  go through `ResourceBundle.locate`. It resolves on the machine
  that built it and `fatalError`s everywhere else.
- **Space identifiers are strings** and case-sensitive; numeric
  strings and integers are equivalent (`"1"` == `1`).

**Read the owning rule file before editing its subsystem.**

| Rule file | Scope (its `paths:` frontmatter decides) | Covers |
|---|---|---|
| [core-boundaries](.claude/rules/core-boundaries.md) | `Sources/KiwiDeskCore` | Core/GUI seam, logging, command records, blocking calls |
| [state-and-layout](.claude/rules/state-and-layout.md) | `State`, `Tiling`, `Layouts`, `Commands`, `App`, `Tabs`, `Models`, crash recovery | Index of the `state-and-layout-*.md` files: flat state, retiles, floats, focus, z-order, snapshots |
| [profiles](.claude/rules/profiles.md) | `Config`, `Profiles`, and the files its family's `paths:` list | Index of the `profiles-*.md` files: keymap seeds, Desktop bindings, migrations, files and sync, screens, holds, writes |
| [config-vocabulary](.claude/rules/config-vocabulary.md) | setting names, `CodingKeys`, copy, and the files its family's `paths:` list | Index of the `config-vocabulary-*.md` files: Lua name first, one noun per concept; the nouns of the bars, windows, Spaces and screens, looks, KiwiHub |
| [accessibility](.claude/rules/accessibility.md) | `AX`, the `EventLoop` files, and the files its family's `paths:` list | Index of the `accessibility-*.md` files: slow AX, off-main reads, bulk passes, float detection, app rules, observers, the heal, boot, processes, shadows, hidden apps, removal distrust |
| [os-private-apis](.claude/rules/os-private-apis.md) | `OS`, `SkyLight*.swift`, `AXHelper.swift`, `GlassActiveAppearance.swift`, and the files its family's `paths:` list | Index of the `os-private-apis-*.md` files: `dlsym` and fallbacks, the WMBridge, Desktop switches and moves, stored values, Desktop reads, WindowServer reads, the desktop's key, the Displays arrangement |
| [lua](.claude/rules/lua.md) | `Lua` | Watchdog, registry refs, refusals |
| [input-and-animation](.claude/rules/input-and-animation.md) | `Keys`, `Events`, `Animation`, frame applier, Space slide, and the files its family's `paths:` list | Index of the `input-and-animation-*.md` files: keyboard, pointer, gestures, focus reports, resize glide, animation, drawn motion |
| [bars](.claude/rules/bars.md) | `Bar`, bar drivers, shelf layouts, glass hosts | Index of the `bars-*.md` files: KiwiShelf, App Bar, Space Bar, reveal, peek, glass |
| [borders](.claude/rules/borders.md) | `Borders`, `Vision`, and the files its family's `paths:` list | Index of the `borders-*.md` files: ring, ring panel, marks, cell plate, pocket, KiwiVision |
| [clipboard](.claude/rules/clipboard.md) | `Clipboard`, its KiwiHub side, Settings card and commands | The history's privacy, its stored format and key, what an open or a delete may drop, what Settings asks first |
| [gui](.claude/rules/gui.md) | `Sources/KiwiDesk` | Index of the `gui-*.md` files: Settings conventions, pictures, presentations, census, the shell, layout and keyboard, colour and glass, Shortcuts, KiwiHub, windows, updates, SwiftUI traps, strings, the CLI |
| [localization](.claude/rules/localization.md) | `Localization`, `Resources/Locales`, the key scripts, and the files its family's `paths:` list | Index of the `localization-*.md` files: `L()` call sites, the Core/GUI seam, worksheets, catalog files, content guards, label wording |
| [tests](.claude/rules/tests.md) | `Tests/**`, and the files its family's `paths:` list | Index of the `tests-*.md` files: what every test owes, shared helpers, machine seams, clocks and awaits, guard proving, device checks |
| [parity-tests](.claude/rules/parity-tests.md) | hand-mirrored field lists | Reflection parity past two mirrors |
| [packaging-and-release](.claude/rules/packaging-and-release.md) | `scripts/build-app.sh`, `scripts/release.sh`, `Package.swift`, workflows, `plugins/` | Index of the `packaging-and-release-*.md` files: the build, notarization, the Sparkle feed, the cut, release notes, publishing, local tooling, CI and its filters, workflow PRs, the released state of closed issues |
| [rule-authoring](.claude/rules/rule-authoring.md) | `.claude/rules/**`, `.claude/agents/**`, `AGENTS.md` | Obligations, not state claims (#614) |
| [subagents](.claude/rules/subagents.md) | `.claude/agents/**`, `scripts/sync-agents.sh` | Agent roster and authoring |
| [docs](.claude/rules/docs.md) | `docs/**` | Which doc owns what, design-decisions charter |
| [site](.claude/rules/site.md) | `site/**`, and the files its family's `paths:` list | Index of the `site-*.md` files: docs plugins, unreleased marker, brand colors, Cloudflare Pages, build-time reads, pages, routes, changelog, downloads, feeds, the site gate |

When a recurring mistake is found, add it to the rule file that
owns the subsystem as an obligation, not a state claim
([rule-authoring.md](.claude/rules/rule-authoring.md)), and refresh
its row, here or in its family's index, only if its scope changed.
