<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)"
    srcset="assets/dark_logo_wordmark.png">
  <img src="assets/logo_wordmark.png" alt="KiwiDesk" width="220">
</picture>

### Tiling that feels like it shipped with macOS.

**Start simple. Grow without limits.** KiwiDesk tiles your windows
the moment you install it — no config required. When you want more,
go deeper: custom Lua, profiles, advanced layouts, per-space rules.
Powerful when you reach for it, never in your way.

<br>

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
[![CI](https://github.com/KiwiCanopy/KiwiDesk/actions/workflows/ci.yml/badge.svg?branch=main&event=push)](https://github.com/KiwiCanopy/KiwiDesk/actions/workflows/ci.yml)
[![License BSL 1.1](https://img.shields.io/badge/License-BSL_1.1-8DB354)](LICENSE)
[![Homebrew](https://img.shields.io/badge/Homebrew-cask-8DB354)](https://formulae.brew.sh/cask/kiwidesk)
[![Release](https://img.shields.io/github/v/release/KiwiCanopy/KiwiDesk?color=8DB354&label=Release)](https://github.com/KiwiCanopy/KiwiDesk/releases/latest)

[Website](https://kiwidesk.kiwicanopy.com/) · [Docs](https://kiwidesk.kiwicanopy.com/docs/) · [Quick Start](https://kiwidesk.kiwicanopy.com/guide/) · [Recipes](https://kiwidesk.kiwicanopy.com/docs/recipes/) · [Changelog](https://kiwidesk.kiwicanopy.com/changelog/) · [Roadmap](ROADMAP.md) · [Discord](https://discord.gg/bYeTrJyZyS) · [Sponsor](https://github.com/sponsors/KiwiCanopy)

<img src="assets/demo-scrolling.gif" width="800"
  alt="Windows gliding sideways through the scrolling layout as focus moves between them">

</div>

## Why KiwiDesk?

I love tiling window managers, but I could never seriously recommend
one to a friend who doesn't live in a terminal. On macOS, most of them
make you write a config file before you can even move a window — they
feel more like a nerd's construction kit than actual software.

I want KiwiDesk to be different. A few ideas drive how I build it:

- **It just works out of the box.** Download it, grant one permission,
  press Start — no dotfiles to get going, and in-app updates so you
  never think about maintenance.
- **Opinionated, but adaptable.** It ships with strong default
  workflows that make sense right away, and you can still bend and
  tweak it to your heart's content.
- **Performance and UI/UX are equally non-negotiable.** I won't trade
  one for the other. If the UI is clumsy, people lose interest or end
  up scripting around it; if it lags, power users leave. It has to feel
  both polished and light.
- **Still very much a nerd's toy.** Approachable doesn't mean
  neutered: there's a Lua config, a proper CLI and an event stream, so
  you can script whatever setup you want.
- **Built to survive macOS updates.** Wherever tiling uses a private
  Apple API, a public route sits beside it, and the few things only
  Apple's own bridge can do switch themselves off after an update
  instead of breaking your desktop.

[How it compares with yabai, AeroSpace and the rest →](https://kiwidesk.kiwicanopy.com/compare/)

[Everything it does, feature by feature →](https://kiwidesk.kiwicanopy.com/nerd/#features)

## Installation

Requirements: macOS 14 or later, on Apple silicon.

```sh
brew install --cask kiwidesk
```

Or **[download the `.dmg`](https://kiwidesk.kiwicanopy.com/)** — the
same signed, notarized app; the cask additionally puts the `kiwidesk`
CLI on your `PATH`. Either way KiwiDesk checks for updates itself.

Installed from the old `kiwicanopy/tap`? KiwiDesk keeps updating
itself. To move it to the official cask, keeping your settings, run
`brew uninstall --cask kiwidesk && brew install --cask kiwidesk`,
then `brew untap kiwicanopy/tap`. Open KiwiDesk again afterwards,
and rerun `kiwidesk service start` if you used it.

With Nix, the [KiwiCanopy flake](https://github.com/KiwiCanopy/nix)
installs the same app through Home Manager (`programs.kiwidesk`), CLI
included. That copy updates with `home-manager switch`.

To uninstall, run `brew uninstall --zap --cask kiwidesk`; a `.dmg`
or Nix install takes a few manual steps, listed under
**[Uninstall](docs/index.md#uninstall)**.

On first launch a wizard walks you through the Accessibility
permission; nothing moves until you press **Start Tiling**. The
**[Quick Start](https://kiwidesk.kiwicanopy.com/guide/)** takes you from
there; Settings, the CLI and Lua are in the
**[docs](https://kiwidesk.kiwicanopy.com/docs/)**.

### Building from source

For contributors, or to run an unreleased commit. Requirements:
Xcode 27+ / Swift 6.4 (the app itself runs on macOS 14+).

```sh
git clone https://github.com/KiwiCanopy/KiwiDesk.git
cd KiwiDesk
swift build -c release
.build/release/KiwiDesk           # run the app
```

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md); AI coding
agents are welcome. To report a vulnerability, see [SECURITY.md](SECURITY.md).

Questions and ideas go to
[Discussions](https://github.com/KiwiCanopy/KiwiDesk/discussions), where
the answer helps the next person too. To chat, share a setup or follow
releases, join the [Discord](https://discord.gg/bYeTrJyZyS).

## License

[Business Source License 1.1](LICENSE): using KiwiDesk is free, at home
and at work; offering, selling, bundling or hosting it or a derivative
as a product or service needs a commercial license. Each version
becomes [MIT](https://opensource.org/license/mit) four years after publication.

---

KiwiDesk's source is public. If you like it, leave a ⭐ — it is the
one thing that helps other people find it.

<div align="center">
<br>
<sub>A <a href="https://kiwicanopy.com"><strong>KiwiCanopy</strong></a> project — Because our time
is precious 🥝</sub>
</div>
