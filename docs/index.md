---
title: KiwiDesk Documentation
description: A tiling window manager for macOS — docs home.
---

# KiwiDesk Documentation

KiwiDesk is a tiling window manager for macOS. Windows live in
a flat list per space, layouts are pure functions over that
list, and everything is configurable twice over: visually in
the Settings app, or in Lua (`~/.config/KiwiDesk/init.lua`).

## Where to go

- **[Quick Start](https://kiwidesk.kiwicanopy.com/guide/)** — new
  to tiling? Install KiwiDesk, learn the first shortcuts and meet
  the layouts.
- **[User Guide](user-guide.md)** — what the Settings app
  cannot tell you: how settings interact, where things live,
  which profile loads.
- **[Spaces & Desktops](spaces-and-desktops.md)** — how your
  screens, macOS's Desktops, profiles and KiwiDesk's Spaces
  fit together.
- **[Lua Reference](lua-reference.md)** — the complete
  `init.lua` API, every setting in *expects → does → example*
  form.
- **[CLI & IPC](cli.md)** — every command, the event stream,
  and the raw socket protocol.
- **[Actions](commands.md)** — every action a key can run, each
  linked to its Lua reference entry.
- **[AI Apps](cli.md#using-kiwidesk-from-ai-apps)** — connect
  an AI app to KiwiDesk.
- **[Accepted Limitations](accepted-limitations.md)** — behavior
  that is known and stays, each with its reason.
- **[Performance](performance.md)** — what a Space switch costs.
- **[Recipes](recipes/index.md)** — ready-to-copy integrations:
  [SketchyBar](recipes/sketchybar.md),
  [JankyBorders](recipes/jankyborders.md), and
  [more](recipes/misc.md).

## For contributors

- **[Architecture](architecture.md)** — how work flows through the
  code, pipeline by pipeline.
- **[Design Decisions](design-decisions.md)** — the why behind
  settled product and UX behavior.
- **[Settings UI Patterns](ui-patterns.md)** — the shared
  control conventions every Settings surface follows.
- **[Translating](translating.md)** — the localization
  workflow and how to add a language.

## Install

Requirements: macOS 14 or later on Apple silicon.

```sh
brew install --cask kiwidesk
```

Or download the signed, notarized `.dmg` from
[kiwidesk.kiwicanopy.com](https://kiwidesk.kiwicanopy.com/) and
drag KiwiDesk into your Applications folder. It is the same app;
the cask additionally puts the `kiwidesk` CLI on your `PATH`,
which [the CLI page](cli.md) shows how to link after a `.dmg`
install. Either way KiwiDesk checks for updates itself.

Installed from the old `kiwicanopy/tap`? KiwiDesk keeps updating
itself. To move it to the official cask, keeping your settings, run
`brew uninstall --cask kiwidesk && brew install --cask kiwidesk`,
then `brew untap kiwicanopy/tap`. Open KiwiDesk again afterwards,
and rerun `kiwidesk service start` if you used it.

With Nix, the [KiwiCanopy flake](https://github.com/KiwiCanopy/nix)
installs the same app through Home Manager (`programs.kiwidesk`),
with the CLI on your `PATH`. That copy updates with
`home-manager switch`, and Settings says so.

The [User Guide](user-guide.md) covers the starter setup,
**Start at login**, and the Accessibility permission under
[Troubleshooting](user-guide.md#troubleshooting). If windows stop
being managed after an upgrade, re-approve KiwiDesk as described
there.

To build it yourself, `swift build -c release` produces
`.build/release/KiwiDesk`, which takes the same commands.

## Uninstall

Quit KiwiDesk from its menu-bar icon first.

With Homebrew, one command removes the app, the `kiwidesk` link,
the login service and every file below:

```sh
brew uninstall --zap --cask kiwidesk
```

Drop `--zap` to keep your settings for a later reinstall.

From the `.dmg`:

1. If you ran `kiwidesk service start`, run
   `kiwidesk service stop`. Without the CLI link, run
   `/Applications/KiwiDesk.app/Contents/MacOS/KiwiDesk service stop`.
2. Move `/Applications/KiwiDesk.app` to the Trash.
3. If you linked the CLI, remove the link:
   `sudo rm /usr/local/bin/kiwidesk`.
4. Remove the files KiwiDesk keeps in your home folder:

   ```sh
   defaults delete com.kiwicanopy.kiwidesk
   rm -rf ~/.config/KiwiDesk \
     ~/Library/Application\ Support/KiwiDesk \
     ~/Library/Application\ Support/CrashReporter/KiwiDesk_*.plist \
     ~/Library/Caches/com.kiwicanopy.kiwidesk \
     ~/Library/HTTPStorages/com.kiwicanopy.kiwidesk \
     ~/Library/WebKit/com.kiwicanopy.kiwidesk \
     ~/Library/Preferences/com.kiwicanopy.kiwidesk.plist \
     ~/Library/LaunchAgents/org.kiwidesk.KiwiDesk.plist
   ```

   `~/.config/KiwiDesk` holds your settings, profiles and
   `init.lua`; leave it out of the command to keep them.

With Nix, run step 1, then remove `programs.kiwidesk` and run
`home-manager switch`, which removes the app and a managed
`init.lua`; then run step 4.

However you installed it, remove KiwiDesk from **System Settings ›
Privacy & Security › Accessibility**, or **System & App Protection
Override** on macOS 27.3 and later, with the − button; macOS keeps
that entry until you do.

:::unreleased
If you allowed live window previews in the Space overview, remove it from
**Screen & System Audio Recording** there too.

If you use KiwiHub's clipboard history, turn it off in Settings ▸
KiwiHub before you uninstall: that deletes the history and its key.
If KiwiDesk is already gone, step 4 removes the history; delete its
key in Keychain Access, where it is called
**KiwiDesk Clipboard History**.
:::

If you added KiwiDesk to Claude
Desktop, remove it from Claude Desktop's extensions. A folder
chosen under **Sync across Macs** keeps its copy of your configuration.
