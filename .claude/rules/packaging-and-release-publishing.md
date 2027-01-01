---
paths:
  - "scripts/check-homebrew-cask.py"
  - "scripts/update-nix-source.py"
  - "plugins/**"
  - "Sources/KiwiDesk/MCP/MCPInvocation.swift"
  - ".github/workflows/homebrew-watch.yml"
  - ".github/workflows/nix.yml"
  - ".github/workflows/claude-plugin.yml"
  - ".github/workflows/looks-schema.yml"
  - ".github/workflows/release-announce.yml"
  - "scripts/discord-announce"
  - "Sources/KiwiDesk/MCP/MCPTools*.swift"
  - ".github/workflows/changelog.yml"
  - "Sources/KiwiDesk/MCP/MCPDesktopExtension*.swift"
---

# Packaging: what advances after publication

Part of [packaging-and-release.md](packaging-and-release.md),
which holds the family's shared rules and its index.

## A published release is announced on Discord

**A published release is announced on Discord from the same
curated block (#1627), and only once a reader can get it
(#2521).** The post waits for the release sync PR to MERGE and
for the site that merge deploys to SERVE the release:
`.github/workflows/release-announce.yml` runs on that merge's
push to `main` and waits for the bundle's `SUFeedURL` to list
the version before `scripts/discord-announce` posts. Posting
from the sync workflow put v3.2.0's post out while its PR was
still open, so "Check for Updates" from the post answered "up to
date" and the notes page lacked the release. The sync job decides
which merges post: on `release: published`, or on a dispatch that
sets `announce` — how a release whose body was refused at
publication gets its post once the body is fixed — it writes an
`Announce-Release: <tag>` line into the PR body and passes that
body to the auto-merge arming as the squash commit's body, never
leaving it to a repository default; the line alone names the tag.
A plain rebuild writes none and never posts. Where the merge may
not carry the ask — the `github.token` fallback, which the owner
merges by hand, or a tag with nothing left to sync — the sync job
says so in a notice, and a dispatch of the announce workflow
posts the tag behind the same feed wait. Dispatch it only when the
merge commit lacks the line, or the release is posted twice. The script reads the
body through `changelog-sync`'s parser, never the generated list,
and it may not fail a run a re-run would post again: the post
step continues on error, and an unset
`DISCORD_RELEASE_WEBHOOK` skips with a notice
(`DiscordAnnounceTests`, `DiscordAnnounceWorkflowTests`). The
webhook URL is the secret, so nothing prints it. A block with
Spotlight rows posts the rows and not its sections; an uncut post
closes on its changes counted in a sentence, a cut one on the line
naming what was cut, both on how to get the update; no post
carries a download link, and a release with an image posts it as
the embed's image
(`DiscordAnnounceSpotlightTests`, `DiscordAnnounceTests`,
`ReleaseImageTests`).

## Each channel advances only after publication

**Homebrew advances itself; nothing here writes the cask.** The
cask lives in Homebrew/homebrew-cask and its autobump bumps it;
*Homebrew is the deliberate exception* in `docs/design-decisions.md`
owns why and what a stale cask costs. Never add a `no_autobump!` to
it, a workflow here that pushes to that repository, or a cask back
in `KiwiCanopy/homebrew-tap` (retired by KiwiCanopy/homebrew-tap#4).
A cask PR changing its `livecheck` keeps it reading a source only
publication advances — the latest release or the appcast — so a
draft never reaches Homebrew. `.github/workflows/homebrew-watch.yml`
only reads: it reds once the cask lags the latest release past the
grace in `scripts/check-homebrew-cask.py`, and it holds no write
credential (`HomebrewCaskWatchTests`).

**Advance the Nix flake only after publication (#2909).**
`.github/workflows/nix.yml` owns it: the `release.published` event
is the distribution boundary, never the tag push or draft
creation. It picks the release's one ZIP by name, verifies it
against GitHub's SHA-256 digest, and writes with a credential
scoped to `KiwiCanopy/nix` (`NIX_REPO_DEPLOY_KEY`). It rewrites only
`pkgs/kiwidesk/source.json`, through `scripts/update-nix-source.py`,
which refuses a downgrade and a new hash for a published version
(`NixSourceUpdateTests`). A manual dispatch is a retry of that same
published asset, not an alternate way to build or publish one.

**Advance the Claude Code plugin only after publication, and only
from `plugins/` (#2258).** `.github/workflows/claude-plugin.yml`
copies the PUBLISHED tag's `plugins/` folder — never `main`'s, and
a manual dispatch refuses a draft's tag — to
`KiwiCanopy/KiwiDesk-Claude` through that repository's own deploy
key, and stamps the release's version into the plugin manifest
there; the source keeps no version of its own
(`ClaudePluginSyncWorkflowTests`, `ClaudePluginSourceTests` ▸
`noVersionInSource`). KiwiDesk-Claude is an exact mirror, so a
change to the marketplace or the plugin is made in `plugins/` and
never in that repository. A new `kiwidesk mcp` tool owes the
plugin's skill a line (`ClaudePluginSourceTests` ▸
`skillNamesEveryTool`).

**Tell the looks gallery only after publication (#3892).**
`.github/workflows/looks-schema.yml` sends KiwiCanopy/KiwiDesk-Looks
a `kiwidesk-release` dispatch carrying the tag on
`release.published`, never on a tag push, and a manual run refuses
a draft's tag. That repository's sync runs `kiwidesk look-schema`
from the published app, so the event name and the
`client_payload[tag]` key are its contract, and a rename moves it
in step. A missing `LOOKS_DISPATCH_TOKEN` warns and passes, never
failing the release, since the gallery's weekly sync is the
backstop (`LooksSchemaDispatchWorkflowTests`).

## The MCP verb and server name are a stored contract

**The server's verb and name are stored outside this repository.**
Every installed Claude Desktop extension bakes `kiwidesk mcp`'s
verb into its launcher, and the published plugin starts the
server by that verb under `MCPInvocation.serverName`, so renaming
either breaks installs nobody can reach. A rename is a crossing:
keep the old spelling answering, and ship the plugin's new
spelling in the same release (`MCPInvocationContractTests` pins the
stored spellings).
