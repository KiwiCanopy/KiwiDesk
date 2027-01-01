---
paths:
  - "scripts/build-app.sh"
  - "scripts/appcast-sync"
  - "scripts/changelog-sync"
  - "scripts/protect-main.sh"
  - "scripts/release.sh"
  - "scripts/ci-passed"
  - "scripts/ci-release-only"
  - "scripts/bump-version.sh"
  - "scripts/install-hooks.sh"
  - "scripts/update-nix-source.py"
  - "scripts/check-homebrew-cask.py"
  - "scripts/pre-commit"
  - "scripts/issue-release-state"
  - "scripts/gate-lock"
  - "scripts/gate-bin/**"
  - "scripts/prune-builds"
  - "scripts/prune-tmpdir"
  - "scripts/resolve-packages"
  - "Package.swift"
  - ".github/workflows/**"
  - "plugins/**"
  - "Sources/KiwiDesk/MCP/MCPInvocation.swift"
  - "**/ResourceBundle*.swift"
---

# Packaging, signing & release

Canonical for this subsystem (AGENTS.md §5 indexes it). This
file holds the family's shared rules and the index of its
siblings below.

## Which file owns this door

Read the sibling before you add or change a door of its kind. A
sibling loads only for a file its `paths:` match. A new file may
match none, or only some of those that bind it, and so may an
existing file that starts doing what a sibling governs. Find every
row its doors fall under, and add the file to each sibling's
`paths:` that misses it in the same change.

| File | Read it before you touch |
|---|---|
| [build](packaging-and-release-build.md) | the bundle `build-app.sh` assembles: the SDK stamp, the plist, license texts, the signing order |
| [notarization](packaging-and-release-notarization.md) | notarizing, stapling and checking each artifact; attaching every artifact to the release |
| [sparkle-feed](packaging-and-release-sparkle-feed.md) | the feed keys and URL, the appcast written from published releases, a typed item's notes, the feed's admission clauses, the EdDSA signature |
| [release-cut](packaging-and-release-release-cut.md) | `release.sh` and its two phases, the gate, the version, the build stamp, signing credentials, the release image |
| [release-notes](packaging-and-release-release-notes.md) | the release body's form, curating the highlights, publishing the draft |
| [publishing](packaging-and-release-publishing.md) | Discord, Homebrew, the Nix flake, the Claude Code plugin, the looks gallery, the MCP verb |
| [local-tooling](packaging-and-release-local-tooling.md) | pruning build output and temp folders, the git hooks |
| [ci](packaging-and-release-ci.md) | the Xcode pin, CI's trigger lists and jobs, the warning ratchet, workflow security, workflow secrets, package resolution, what the CodeRabbit app may do |
| [ci-filters](packaging-and-release-ci-filters.md) | which jobs a change runs: the ignore list, the instruction lane, the site check, a main push's skip, a path a rule pins |
| [workflow-prs](packaging-and-release-workflow-prs.md) | a workflow that opens a PR: the watchers, the app-font PR, a workflow PR's token, its CI and its arming |
| [issue-state](packaging-and-release-issue-state.md) | the `fixed-on-main` label, the milestone a landed issue gets, the comment to its reporter on publication |

## The architecture claim travels with the build

**A published requirement naming an architecture is a claim about
the artifact, so it moves in the same change set as anything that
could change what the artifact runs on.** Since #904 several
surfaces say *Apple silicon* — find them with
`grep -rn "Apple silicon" README.md docs/ site/src/`, rather
than trusting a list here that drifts the moment a seventh
surface says it. They say it because `build-app.sh` passes no
arch flag while the release workflow builds on an arm64 runner —
two facts with nothing connecting them and no guard over
either.

The asymmetry is what earns the rule. While the cask was the only
install path its `depends_on arch: :arm64` refused an Intel
machine outright; a promoted download has no such gate, so the
sentence on the page IS the gate. Ship a universal binary and six
places quietly under-promise; move to an Intel runner and they
lie, in the direction that hands a stranger an app that will not
launch.

So: changing the arch the release builds for is not done until
those readers are changed with it. `docs/design-decisions.md` ▸
*Two install paths* owns why the download exists; this owns what
it must keep telling the truth about.

## Never `Bundle.module` in code that runs from the `.app` (#89)

Go through `ResourceBundle.locate` (`Bundle.kiwiDeskCore` /
`Bundle.kiwiDeskGui`).

SwiftPM's generated accessor searches `Bundle.main.bundleURL`,
which is the executable's directory for a bare binary but the
**bundle root** inside an `.app` — and codesign refuses to seal a
bundle with anything loose there ("unsealed contents present in
the bundle root", `Sealed Resources=none`). So the only location
that accessor accepts is one a distributable app cannot use, and
the resources live in `Contents/Resources` instead.

**The trap is that this cannot be caught on the machine that
built it.** The accessor's second candidate is an absolute path
into the `.build` directory that compiled it, so locally it
always resolves and any layout looks correct; elsewhere — or
after deleting `.build` — it matches neither candidate and calls
`fatalError`. A hard crash at first access, not a quiet fallback
to defaults. Verifying that the files are *present* in the bundle
proves nothing about this; only launching a copy with `.build`
moved aside does.
