---
title: CLI & IPC Reference
description: Every command, the event stream, and the raw socket protocol.
---

# CLI & IPC Reference

One binary is both the app and the CLI:

```sh
kiwidesk                      # run the window manager
kiwidesk <command> [args...]  # send a command to the app
kiwidesk help                 # local usage
kiwidesk --version            # local version (no app needed)
kiwidesk list_commands        # every command, grouped
kiwidesk help <name>          # one command's arguments
```

> The Homebrew cask and the Nix package put it on your `PATH` as
> lower-case `kiwidesk`, which every example here uses. A source build
> produces `.build/release/KiwiDesk` instead — same commands, so
> substitute that path for `kiwidesk` throughout. The capitalized
> `KiwiDesk` elsewhere on this page is the Lua global, the config
> directory, or the product name.

**Installed from the `.dmg`?** The app bundle carries the same
executable; the cask only links it onto your `PATH`. Do that once
yourself:

```sh
APP=/Applications/KiwiDesk.app
sudo mkdir -p /usr/local/bin
sudo ln -sf "$APP/Contents/MacOS/KiwiDesk" /usr/local/bin/kiwidesk
```

Set `APP` to wherever the app is, such as
`~/Applications/KiwiDesk.app`. The `mkdir` is there because
`/usr/local/bin` may not exist on a Mac that has never had
Homebrew. Link, never copy: a copy fails its signature check.

The link points at the app where it was. If you move the app,
the shell answers `command not found: kiwidesk`: run the lines
again with the new `APP`.

A directory you own works without `sudo` as long as your shell
already searches it; `~/.local/bin` is **not** on the macOS
default `PATH`, so it needs adding first.

Commands are sent over a UNIX domain socket at
`~/Library/Application Support/KiwiDesk/KiwiDesk.sock`.

Exit code is 0 on success, 1 on error; data goes to stdout, the
error message — and, on some successes, a note — to stderr.

Data on stdout is JSON with its object keys **sorted**, indented
when stdout is a terminal and compact — one line — when it is
piped or redirected. `subscribe` is unaffected either way: its
stream is newline-delimited JSON, one event per line, whatever
stdout is.

## Version

```sh
kiwidesk --version   # or -v; works without the app running
```

Prints `<semantic version> (<short commit>)`, e.g. `0.1.0
(abc1234)`, or just the semantic version when the commit is
unknown: only a release build knows its commit, so a build you
make yourself prints the bare version. The same information is
available over IPC/Lua as the `version` command — see the table
below.

## Discovering Commands

```sh
kiwidesk list_commands              # every command, grouped
kiwidesk help scroll.set_anchor     # one command in full
kiwidesk list_commands --json       # the same, machine-readable
```

Both work **without the app running**: the listing describes the
API the binary was built with, carries no app state, and asks
nothing over the socket.

`list_commands` prints one block per group: the `KiwiDesk` table
first (the commands a keybinding usually names), then each layout
and bar namespace. Every line carries the command's arguments and
a one-line summary:

```
scroll
  set_anchor <anchor>                Sets where the focused …
  set_orientation <orientation>      Sets whether columns scroll …
  set_slot_size_override <space> <size>   Overrides the slot …
```

Required arguments are in `<angle brackets>`, optional ones in
`[square brackets]`. A command the CLI cannot reach is marked:
`(lua only)` for the entry points that live on the Lua table
alone (`bind`, `on`, `exec`, …), `(cli only)` for the commands
a config never calls, such as `subscribe`.

Naming one command prints its full signature, including the legal
values of an enum argument and the Swift type they come from:

```
$ kiwidesk help scroll.set_anchor
scroll.set_anchor <anchor>

  Sets where the focused window comes to rest in the viewport.

arguments:
  anchor        choice
                  center | start | end | follow
                  (ScrollingParams.Anchor)

  lua: scroll.set_anchor(anchor)
  cli: kiwidesk scroll.set_anchor <anchor>
```

Those values are **read from the decoder that accepts them**, so
the listing cannot fall behind the code.

A misspelled name fails with a suggestion and exit code 1:

```
$ kiwidesk help focsu
error: unknown command: focsu (did you mean focus?)
```

Unlike the did-you-mean hint on an unknown *command*, this one
will point at a Lua-only name.

**Text or JSON.** A terminal gets the text above; a pipe or a
redirect gets JSON. `--json` forces JSON either way. An
unrecognised option is an error, not a silent no-op.

`list_commands` returns `{"commands": <count>, "groups": [...]}`,
each group carrying one object per command — `name`,
`qualified_name`, `group`, `command`, `channel`, `summary`,
`aliases`, and an `arguments` array whose enum entries add
`values`.

Each command object also carries `destructive`: `true` for a
command that cannot be undone
([Using KiwiDesk from AI Apps](#using-kiwidesk-from-ai-apps)).

Each command object carries `kind`: `action` for a command that
does something, `setting` for one that changes a value, `query`
for one that only answers. `--kind action`, `--kind setting` or
`--kind query` keeps only that kind, in text or JSON:

```sh
kiwidesk list_commands --kind action
```

`--kind` lists; with a command name it is an error. The
[Actions](commands.md) page lists every action a key can run.

The Swift type an enum's values were read from is **not** a JSON
field; it appears in the terminal rendering only. `values` is
what answers "what may I send".

Bare `kiwidesk help` (and `--help` / `-h`) still prints the short
usage block. Add a name, or `--json`, to get the API instead.

## Shell Completion

`kiwidesk completion zsh`, `bash` or `fish` prints a completion
script. It completes command names, an argument's legal values,
event names, and — while the app runs — Space ids, window ids,
profile names and look names. The script asks the binary for every
answer, so it never needs regenerating after an upgrade.

```sh
# zsh: add to ~/.zshrc, after compinit
source <(kiwidesk completion zsh)
# bash: add to ~/.bash_profile
eval "$(kiwidesk completion bash)"
# fish
kiwidesk completion fish > ~/.config/fish/completions/kiwidesk.fish
```

## Using KiwiDesk from AI Apps

`kiwidesk mcp` runs a [Model Context Protocol](https://modelcontextprotocol.io)
server on stdin and stdout, so an AI app that launches local MCP
servers — Claude Desktop, Claude Code, Cursor, Codex — can drive
KiwiDesk. Point the app at the binary inside the bundle; most apps
take this entry, and one with its own config format takes the same
`command` and `args`:

```json
{
  "mcpServers": {
    "kiwidesk": {
      "command": "/Applications/KiwiDesk.app/Contents/MacOS/KiwiDesk",
      "args": ["mcp"]
    }
  }
}
```

Settings ▸ AI ▸ Other AI apps ▸ **Copy** puts a short
prompt carrying this entry, with the path of the copy you are
running, on the clipboard: paste it into the AI app, which adds
the server itself or walks you through it. The same page has
ready-made prompts that have the AI app ask you what you want, one
question at a time.

**Add…** in the Claude Desktop row of the same page builds a Claude
Desktop extension for the copy you are running and opens it in Claude
Desktop, which asks you to install it. The extension starts that
copy, so after moving KiwiDesk add it again.

In Claude Code, the KiwiDesk plugin adds the server and a skill
(`/kiwidesk:drive`) on how to change things live and keep them:

```sh
/plugin marketplace add KiwiCanopy/KiwiDesk-Claude
/plugin install kiwidesk@kiwidesk
```

It finds KiwiDesk in `/Applications`, in `~/Applications` or as
`kiwidesk` on your `PATH`.

The server speaks MCP `2026-07-28` and, after an `initialize`,
`2025-11-25` and `2025-06-18`. It offers these tools:

| Tool | Does |
|---|---|
| `list_commands` | Every command the tools can send, filtered by name, group or summary, the destructive ones marked |
| `help` | One command's arguments, as `kiwidesk help <name> --json` returns them |
| `get_state` | `get_state`'s answer |
| `run` | One command that can be undone |
| `run_batch` | Up to 100 commands in order, stopping at the first failure |
| `run_destructive` | One command that cannot be undone |
| `keep` | Makes this session's setting changes permanent |
| `looks` | The `look.*` verbs as one tool: list, inspect, wear and save looks |
| `app_rules` | The `app_rule.*` verbs as one tool: list app rules, and set or remove which Space an app opens in and which windows float |
| `diagnose_window` | Why a window floats, tiles or opens where it does: `explain_window` for a window, `explain_app` for an app whose window KiwiDesk does not manage |
| `kiwivision` | The `kiwivision.*` verbs as one tool: read what KiwiVision shows, turn it or a lens on and off, change its settings, and define or delete a lens |

`list_commands` and `help` answer without the app; the others
need it running. A command `list_commands --json` marks
`destructive` goes only through `run_destructive`, and `run` and
`run_batch` refuse it. `run_destructive` carries MCP's destructive
hint, which an AI app that honours it turns into a question to you
before the command runs. A shortcut verb saves at once, so `run`
tells the AI app to show you the mapping and ask first. `subscribe` and the Lua-only verbs are
not offered.

:::unreleased
A `clipboard.set_*` command saves at once too, and `run` tells the AI
app to say so.
:::

The `list_commands` tool also takes `kind` (`action`, `setting` or
`query`), and each row it returns carries its `kind`.

Two more tools read the documentation the running copy of KiwiDesk
ships, without the network:

| Tool | Does |
|---|---|
| `docs_search` | Ranked sections for `query`: page, anchor, heading and a snippet. `section` narrows to a page or to `page#anchor`; `limit` is 1 to 20, 5 when omitted. An empty `query` lists the pages, their sections and the app version |
| `docs_get` | The exact text of the section `page` and `anchor` name, the page's opening without `anchor`; a long section comes in parts, picked with `part` |

They cover this page, the [Lua reference](lua-reference.md), the
[user guide](user-guide.md),
[Spaces and Desktops](spaces-and-desktops.md), the
[actions](commands.md), the
[accepted limitations](accepted-limitations.md) and the
[recipes](recipes/index.md), and answer without the app. A figure
is returned as its description.

`help` and each `list_commands` row carry `lua`, the command's
`init.lua` call, and `docs`, the `page` and `anchor` of its Lua
reference section for `docs_get`. A command Lua cannot call has no
`lua`, and one no Lua reference heading names has no `docs`.
`kiwidesk help <name> --json` carries `lua` too.

An AI app opens the apps it needs with `run` and
`open_in_background`, which leaves your focus where it is
([`open_in_background`](lua-reference.md#open_in_background)).

An AI app reads Config Issues and the sync folder's status by
sending `get_config_status` through `run`. When `keep` cannot write
a change because a newer KiwiDesk wrote the file it goes to, it
says so (`newer_format`) instead of reporting a plain failed write.

`looks` takes an `action` — each `look.*` verb that can be undone —
and that verb's arguments by name; `look.delete` goes through
`run_destructive`. The AI page's **Make a new look** prompt offers to
match your wallpaper from a screenshot you give the AI app, rather
than KiwiDesk reading the wallpaper.

`app_rules` takes the same shape over the `app_rule.*` verbs. An app
is named by the `bundle_id` `get_state` lists for its windows.

`diagnose_window` takes exactly one of `window` (an id from
`get_state`'s `windows`) or `app` (a bundle id), and sends
`explain_window` or `explain_app`
([`explain_window`](lua-reference.md#explain_window)); `window` has
no focused-window default here.

`kiwivision` takes an `action`, as `looks` does, over every
`kiwivision.*` verb, `kiwivision.current` among them;
`define_lens` takes `table`, the lens as a JSON object string.

:::unreleased
`keep` writes a KiwiVision change too, except a lens list in which a
lens has a fade of its own.
:::

A setting changed through MCP is live but not kept, and every
command result after the change tells the AI app so, with where
`keep` would write it: the live profile, or the shared look for a
look setting of a profile that wears it — a kept look setting
changes every profile wearing that look, and `keep` names them. An
app rule the live profile does not hold for itself is kept in the
shared rules, which every profile without its own rule for that app
follows, and removing one of those takes it from every profile
holding it; `keep` names every profile whose rule changed.
Say "keep" and `keep` writes those changes as they are now; a
change `init.lua` owns, one made while no saved profile is live, or
one belonging to a Space that is not in the profile is named but
cannot be kept. So is a Space's screen pin or a screen's number, which
only `save_profile` stores. An app-wide change is kept in `gui.json`, with or
without a saved profile. A change a Settings Save
stored, or one set back to its saved value, needs no keep. A config
reload, a profile load, a built-in layout's apply or Settings that
puts another value there before the keep replaces it, and the AI
app is told. A command the binary does
not know is refused rather than sent. `get_state` hands the AI
app your window titles.

So do `diagnose_window` and `list_windows`, which the AI app can
send through `run`.

ChatGPT reaches only remote MCP servers, so it needs
[OpenAI's Secure MCP Tunnel](https://developers.openai.com/api/docs/guides/secure-mcp-tunnels)
in front of `kiwidesk mcp`; KiwiDesk itself opens no network port.
With a tunnel created in your OpenAI Platform organization and a
runtime key in `CONTROL_PLANE_API_KEY`, OpenAI's `tunnel-client`
runs the server for it:

```sh
tunnel-client init --sample sample_mcp_stdio_local \
  --profile kiwidesk --tunnel-id <tunnel id> \
  --mcp-command "/Applications/KiwiDesk.app/Contents/MacOS/KiwiDesk mcp"
tunnel-client run --profile kiwidesk
```

Then add a connector in ChatGPT whose connection is that tunnel.

## Drawing a Look's Preview

`kiwidesk preview <look.json> <out.png>` draws an exported look
file as a 768 × 480 PNG: the picture its tile in Looks &
Animations shows, drawn larger and with the pocket standing on the
Space Bar's edge unless the look sets its own, over the default
settings on four Spaces in dark mode. It reads the file as Import…
does and needs no running app. Finder, Safari and Mail in the App
Bar take this Mac's own icons, unless the look draws App Font
symbols, so the PNG can differ between macOS versions. A font
family the Mac lacks draws as `"System"`, as on the bars
([`kiwishelf.set_font_family`](lua-reference.md#kiwishelfset_font_family)).

```sh
kiwidesk preview ~/Desktop/Dusk.json ~/Desktop/Dusk.png
```

## Printing the Look Vocabulary

`kiwidesk look-schema` prints, as JSON, every setting a look file
may carry and the values this build imports for each, as a look
file stores them: a style path's kind (`bool`, `number`, `enum`,
`font` or `gaps`), a number's `[min, max]` with `null` for an open
end, an enum's choices, the colour paths and which colours may be
Automatic, beside the build's version (`kiwidesk`) and the look
file format it writes (`look_format`). It reads no file and needs
no running app. The KiwiDesk-Looks gallery runs it on each release
to keep its schema in step.

```sh
kiwidesk look-schema > look-schema.json
```

## Service Control

```sh
kiwidesk service start     # LaunchAgent: run at login,
                           # restart after crashes
kiwidesk service stop
kiwidesk service restart
kiwidesk service status    # loaded? running? pid?
```

`start` bootstraps the agent when it isn't loaded, and
**relaunches it when the job is loaded but idle** — the state a
quick-menu Quit leaves behind. It no-ops with `KiwiDesk service
is already running` only when a process is actually running. `stop` prints
`KiwiDesk service is not running` cleanly when nothing is
loaded. `restart` boots the job out and back in; when nothing
was loaded it reports `KiwiDesk service was not running —
started it`. `status` reports the loaded/running state and the
pid. A real `launchctl` failure exits non-zero; the ordinary
already-running / not-running cases exit 0. `start` while
KiwiDesk is already running loads the agent, whose `RunAtLoad`
spawns one supervised launch; it finds the instance lock held,
brings the running copy forward once — taking focus from your
terminal — and exits cleanly.

`stop` also deletes `~/Library/LaunchAgents/org.kiwidesk.KiwiDesk.plist`,
so the service stays off after the next login; `start` writes it
again. Run on its own, `stop` deletes a plist an earlier release
left behind.

`start` and `restart` refuse a copy opened straight from
Downloads, which macOS runs from a temporary location that
changes each time it starts: move `KiwiDesk.app` to
`/Applications` and run them from there.

`restart` of a running service leaves your windows where they
are: the app is told first, spreads nothing out on its way down,
and the new process picks the windows up in place, sizes
included. It does so only when the program the service will start
is signed like the one running; otherwise, and on `stop`, the
windows are spread out per `quit.layout` as on any quit.

**This service is the only way to get crash supervision** (#1071),
and Settings offers no switch for it. Settings ▸ General's
**Start at login** is the `SMAppService` login item (visible in
System Settings ▸ Login Items) and nothing else — it never
touches this agent, and this agent never touches it.

Both launch at login. The single-instance lock keeps that to one
process, but only the launch that *wins* is supervised, so
running both makes supervision a coin flip (see
[Accepted limitations](accepted-limitations.md)). Run one: this
service if you want crash restart, the login item if you do not.
While the service is loaded, the Settings switch shows as on and
inert, saying so. `service status` adds a `login item:` line
reporting the login-item state, and `service start` prints a note
when the login item is *also* on, saying that two mechanisms will
start KiwiDesk and to run one. These strings are the login item's
only appearance in CLI output.

## Exporting the Log

KiwiDesk writes its diagnostic lines to the macOS unified log
under its own subsystem, at default level and with the text
public, so the shipped app's log is readable on any Mac with no
debug build and no extra permission. For a bug report, use
**Export…** in [General ▸ Files & Reset ▸ Log](user-guide.md#troubleshooting):
its file also opens with the version, the screen count and the
settings changed from the defaults. For a time range Settings does
not offer, write the log lines alone to a file:

```sh
/usr/bin/log show --last 15m \
  --predicate 'subsystem == "com.kiwicanopy.kiwidesk"' \
  --style compact > ~/Desktop/kiwidesk-log.txt
```

Reach back to just before the problem happened — `--last 15m`,
`--last 2h`, or `--start "2026-09-02 09:40:00"` for an exact
window. This raw file can contain your home folder's path with your
account name, and names of apps and windows, so look through it
before you attach it to the issue. Spell out `/usr/bin/log`: a shell
alias named `log` is common.

To watch live while reproducing:

```sh
/usr/bin/log stream --predicate 'subsystem == "com.kiwicanopy.kiwidesk"' --style compact
```

`kiwidesk debug_log [message]` writes a marker line into this
same log — one before and one after a repro brackets it; it
exports nothing.

## Checking the Private Fast Paths

KiwiDesk reaches some of macOS through private WindowServer
calls, each with a public fallback or, where macOS offers none, a
refusal. A new macOS can drop any of them without a crash, so
`self_test` asks the running app which ones still answer:

```sh
kiwidesk self_test          # a table on a terminal
kiwidesk self_test --json   # JSON, as a pipe also gets
```

Each path gets one verdict:

- `works` — it answered, and a second reading agreed.
- `answered` — it answered, and nothing else can read the same
  thing to check it: it is alive, no more.
- `resolved` — it is there, but the check never calls it: it
  writes, or calling it would take something KiwiDesk needs.
- `absent` — macOS no longer has it; the fallback runs.
- `failed` — it is there but answered nothing, or disagreed.
- `inconclusive` — it is there, with nothing to check it against
  (KiwiDesk showing no window, say).

The check only reads: it moves no window, switches no Desktop and
changes no setting. The JSON carries `macos`, a `counts` object by
verdict, and a `probes` array of `name`, `kind` (`symbol` or
`bridge_class`), `home`, `verdict` and `detail`. CLI only — Lua
cannot call it.

`kind` may also be `objc_method`: a private AppKit method
KiwiDesk answers on its own panels — `_hasActiveAppearance`,
which gives KiwiDesk's glass the bright edge of a focused window
(#2569). Its row reads `answered` while macOS still asks it and
`absent` once it stops, when that glass draws its plain look.

The exit code is 2 when any path `failed`, and 0 otherwise —
`absent`, `resolved` and `inconclusive` are findings, not
failures. 1 still means the command itself did not get through.

## Commands

A `set_*` command writes no file, unless its entry says that it
saves: it changes the running value only.
[`save_profile`](lua-reference.md#save_profile-load_profile-delete_profile-set_default_profile)
keeps what it captures, and so does a Settings Save for a setting
the live profile stores; any other value lasts until a profile
load or a config reload sets it again, or until KiwiDesk quits.

:::unreleased
A command that takes a table or a list from Lua also takes it as
one argument of JSON text: a per-edge gap, a list of Spaces, layouts
or apps, a gesture split, a shortcut's arguments, an area's rects.
An argument that does not start with `{` or `[` keeps its own
reading.

```bash
kiwidesk set_gap_global '{"top":4,"bottom":4,"left":8,"right":8}'
kiwidesk set_mode_cycle '["bsp","stack","monocle"]'
```
:::

`focus_space_previous`, `focus_space_next`, `focus_space_back`,
`focus_space_forward` and `set_space_history` step through the
Spaces by their order and by the ones you visited
([`focus_space_back`](lua-reference.md#focus_space_back--focus_space_forward)).
`set_desktop_cue` turns off the plate a Desktop switch shows
([`set_desktop_cue`](lua-reference.md#set_desktop_cue)).

`focus_display_last` goes to the screen you were on before, and
`focus_display` takes `left|right|up|down` to the nearest screen
that way, stopping at the edge; neither takes other arguments
([`focus_display_last`](lua-reference.md#focus_display_last--focus_display)).

`focus_space_last` toggles between the last two Spaces you visited
([`focus_space_last`](lua-reference.md#focus_space_last)).

`open_in_background` takes an app bundle id, and optionally a
Space id to put its windows in and a Desktop number to send them
to (`kiwidesk open_in_background com.apple.Music "" 2`), and opens
the app
without taking the focus: it launches it, or asks a running app
with no window for one, and does nothing when the app has a
window anywhere. When the app brings itself forward anyway,
KiwiDesk hands the focus back once
([`open_in_background`](lua-reference.md#open_in_background)).

`focus_app_window` takes `next|prev` and focuses the focused app's
next or previous window, on any Space, screen or Desktop, in the
order a repeat `focus_or_spawn` press walks; unlike macOS's own
**Move focus to next window**, it reaches past the current Space
([`focus_app_window`](lua-reference.md#focus_app_window)).

`focus_space_window` takes `next|prev` and focuses the Space's
next or previous window, along the row on Scrolling and Monocle
([`focus_space_window`](lua-reference.md#focus_space_window)).

`move_to_display_last` and `move_to_display` move the focused
window into the Space another screen shows, the screen
`focus_display_last` or `focus_display` would go to; their
`_and_follow` forms go with it. `move_to_display` and
`move_to_display_and_follow` take `left|right|up|down`; none of
the four takes a window id
([`move_to_display_last`](lua-reference.md#move_to_display_last--move_to_display)).

`set_space_transition` picks how an explicit Space switch shows itself, and
`set_space_slide_duration` paces the slide
([`set_space_transition`](lua-reference.md#set_space_transition)).

`set_space_scroll_transition` picks the same for the scroll Space
step, apart from every other Space switch
([`set_space_scroll_transition`](lua-reference.md#set_space_scroll_transition)).

`animations.set_on_state_change` animates a window floating,
maximizing or going into the Pocket and out, the last as a brief
pocket
([`animations.set_on_state_change`](lua-reference.md#animationsset_on_state_change)).

`center_floating` and `size_floating` follow it too.

`kiwishelf.set_pocket_edge top|bottom|left|right` (default
`bottom`) and `kiwishelf.set_pocket_position 0–100` (default `82`)
place the pocket
([`kiwishelf.set_pocket_edge`](lua-reference.md#kiwishelfset_pocket_edge)).

`kiwishelf.set_pocket_visibility always|auto|hidden` (default
`always`) sets when it shows, per profile
([`kiwishelf.set_pocket_visibility`](lua-reference.md#kiwishelfset_pocket_visibility)).
`pocket.set_capacity` fails naming it.

`kiwishelf.set_pocket_drag_reveal true|false` (default `true`) sets
whether a window drag brings the pocket out, per profile
([`kiwishelf.set_pocket_drag_reveal`](lua-reference.md#kiwishelfset_pocket_drag_reveal)).

`kiwishelf.set_reading_contrast 1–4.5` (default `2.2`) sets the
contrast text keeps where the fill fades on KiwiHub, the plates
and the peek; `1` leaves the full fade
([`kiwishelf.set_reading_contrast`](lua-reference.md#kiwishelfset_reading_contrast)).

`set_mode_cue` turns off the plate `cycle_mode` shows
([`set_mode_cue`](lua-reference.md#set_mode_cue)).

`set_modifier_sides` takes `true|false` (default `false`) and
makes a shortcut written with a side, such as `rcmd+h`, keep it
([`set_modifier_sides`](lua-reference.md#set_modifier_sides)).

:::unreleased
### The Shortcut Base

`set_shortcut_base control+option|hyper` does what **Shortcuts use**
in Settings does and saves at once: the shortcuts and gestures on one
base move to the other, in every profile that shares them. The reply's
`left` lists each one that stayed, `taken` where another has its keys
and `profile` where another profile has its own. It is refused while
Settings holds unsaved changes or a gesture has an unsaved change. CLI
only — Lua cannot call it.
:::

:::unreleased
### Sharing a Value between Profiles

`set_reach <id> <profile>…` does what **Applies to** in Settings does
and saves at once: it gives the live profile's value of one setting to
the profiles you name, the live one among them. `set_reach <id> shared
[profile…]` makes it every profile's, except where a profile has its
own; a profile named after `shared` gives its own up. A profile you
leave out keeps what it has. Where a profile is itself named "shared",
`shared` is refused as the first name.

The `id` is one that [`get_settings`](lua-reference.md#get_settings)
takes, for a value a profile may own: an app rule, a gesture or a
setting such as `/focus_wrap`. A float or tile rule goes with every
rule of its app. A shortcut is `/shortcuts/<layer>/<chord>`, as
`shortcut.list` returns it. A layer is `/layers/<name>`, and there a
profile you leave out loses the layer with its shortcuts.

A KiwiVision lens is `/lenses/<name>`, as
[`kiwivision.current`](lua-reference.md#kiwivisioncurrent) returns it.
Your list is then every profile the lens applies to, and it may leave
out the live one, where a lens that is on goes off. `shared` alone
gives the lens to every profile, those left out before included, and
`none` alone leaves out every profile you have now. Where a profile is
itself named "none" or "shared", that word is refused. It needs no
saved profile live, but the lens has to be saved.

The reply names the `profiles` that now share the value, the ones that
have another, or an equal one of their own (`differing`), and the ones
the call changed (`rule_profiles`), a value that became a profile's own
without moving included. `removed_elsewhere` lists every
shortcut another profile no longer has after the call. A shortcut never
replaces a key sequence, nor a sequence a shortcut: the call is refused
instead. A sequence does replace another one on the same leader. It is also refused while
Settings holds unsaved changes. A rule, a gesture or a setting is
refused while any of them has a change nothing kept, and a `tiling`
value while one of the three has. CLI only — Lua cannot call it.

```bash
kiwidesk set_reach /focus_wrap Work Home
kiwidesk set_reach /shortcuts/default/control+option+h shared
kiwidesk set_reach /lenses/Writing Work Home
```
:::

### Taking Over a Hyper Remap

`take_over_hyper_remap` takes over a Hyper remap another tool
left in place when it is exactly the one KiwiDesk would write for
the chosen key ([`set_hyper_key`](lua-reference.md#set_hyper_key)).
KiwiDesk then removes it when it quits, and an app still listening
for F18 keeps hearing the key. CLI only — Lua cannot call it.

### Backup and Restore

`export_setup <path>` writes the same backup file as **Export…** in
Settings, replacing a file already at that path, and `restore_setup
<path>` does what **Restore…** does: the same refusals, the replaced
files in the Trash, the reload, and unsaved edits in an open
Settings window dropped
([Backups](user-guide.md#moving-to-another-mac-backups)).
`init.lua` is opt-in on both ends: `--include-init-lua` carries it,
and `--init-lua` replaces this Mac's with the backup's where the
backup carries one; the reply's `init_lua` says what happened. The
`kiwidesk` CLI resolves a relative path against your current
directory; any other caller passes an absolute one. CLI only — Lua
cannot call them.

:::unreleased
### Log Files, Looks, Resets and Screen Numbers

`export_log <path> [range]` writes the file the log's **Export…** in
Settings writes, replacing a file already at that path. `range` is
`last_15_minutes` (default), `last_hour` or `since_launch`. The reply
comes once the file is there, with its `path` and the number of
`lines`; it fails where the log has no entry in that time, and while
another `export_log` runs. Paths resolve as above. The file can
name your apps, windows, Spaces, profiles and folders, and show
other personal details; your home folder appears as `~`. CLI only —
Lua cannot call it.

`look.export <name> <path>` and `palette.export <name> <path>` write
the file their **Export…** in Settings writes, replacing a file
already at that path. `look.import <path>` and `palette.import
<path>` save such a file under a free name, which the reply gives as
`look` or `palette`; an import wears nothing. Paths resolve as above.
A look's wallpaper stays out of the file, and out of an import,
unless you add `--include-wallpaper`; `wallpaper` in the reply is
`included`, `left_out`, `none`, or `incomplete` where a picture could
not be read. CLI only — Lua cannot call them.

`look.set_wallpaper <look> <source>` sets a look's wallpaper as its
menu in Settings does. `source` is `file` with a path, `current` for
what each screen shows, `own` for the background a bundled look
draws, or `none` to remove it from a saved look. A bundled look keeps
its own: a copy takes the picture, and the reply gives its name in
`look` with `copied` as `true`. The reply comes once the picture is
stored. After `file` it has the picture's size in `bytes`, and
`large` as `true` past 32 MB; after `current`, what became of each
screen in `wallpaper_screens`. A look you wear changes the screen at
once, and `kept` says whether the profile stored the picture: `false`
while the look itself is not kept. Keep the look, then set the
wallpaper again.

`look.set_shared <profile> <true|false> [shared|profile]` sets
whether a profile wears the shared look. `false` keeps the look it
wears as its own. `true` gives it the shared look and drops its own;
with `profile` as the third argument its look becomes the shared one,
and every profile that wears the shared look changes. It refuses
while Settings holds unsaved edits, while live settings are not kept,
and where `init.lua` owns the settings. CLI only — Lua cannot call
either.

`reset_all_settings` does what **General ▸ Files & Reset ▸ All
settings ▸ Reset…** does, with no confirmation: the removed files
go to the Trash, the config reloads, unsaved edits in an open
Settings window are dropped, and this Mac stops following a sync
folder ([Sync](user-guide.md#keeping-several-macs-in-sync)).
`discard_saved_arrangement` does what **General ▸ Files & Reset ▸
Saved window arrangement ▸ Discard** does. `restore_starter` rebuilds
the Starter for the connected screens and loads it, as **Restore…**
on the Profiles page does, with no confirmation; edits to the Starter
are gone, and unsaved edits in an open Settings window stay. It
returns the Starter's name in `profile`, and fails where there is no
Starter. `renumber_screen <screen> <number>` gives a connected screen
another Screen number, and the screen that had it takes the old one.
Pins and per-screen values follow their number; a temporary Space
and a Space without a pin stay on their screens. It refuses a number
past the connected screens, and one whose areas do not fit the
screen. It lasts for the session; `save_profile` stores it. CLI
only — Lua cannot call them.

### Renaming and Reordering Spaces and Lineups

`rename_space <old> <new>` renames a Space of the live profile: its
windows stay, and its layout, pin, app rules, shortcuts and gestures
follow. `rename_lineup <old> <new>` renames one of the profile's
lineups, and the shortcuts and gestures showing it follow. A shared
one stays as it is for the other profiles while one of them still has
the old name. The reply's `rule_profiles` lists the profiles whose app
rules, shortcuts or gestures changed. Both refuse a taken name, while Settings has
unsaved changes, and while a newer KiwiDesk wrote `gui.json` or any
profile. `move_space <space> <position>` and
`move_lineup <name> <position>` give it another place in the list,
counted from 1; a lineup counts among those for as many screens. All
four write the profile at once. They refuse where `init.lua` owns the
config, a Space the profile does not store, and a temporary lineup or
one `define_lineup` declares. CLI only — Lua cannot call them.
:::

### Reading Settings and Wearing Looks

`get_config_status` returns the Config Issues and the sync
folder's status
([`get_config_status`](lua-reference.md#get_config_status)).

:::unreleased
It also says whether macOS allows live window previews.
:::

`get_settings [pointer] [space]` reads the live settings back, by
the same ids `keep_settings` takes
([`get_settings`](lua-reference.md#get_settings)):

```bash
kiwidesk get_settings /settings/layout/stack/stack_position
kiwidesk get_settings /settings/layout/stack/stack_position 3
```

`look.list`, `look.current`, `look.apply <name>`, `look.save
<name>` and `look.delete <name>` reach the look library
([Looks](lua-reference.md#looks)). `look.apply` wears a look
without writing it.

`look.show_picker` opens the look picker on the focused screen, or
closes it. See
[look.show_picker](lua-reference.md#lookshow_picker).

:::unreleased
### Opening Windows and Quitting

`open_settings [page]` opens the Settings window and brings it to
the front. See [open_settings](lua-reference.md#open_settings).

`open_config_issues` opens the Config Issues window. See
[open_config_issues](lua-reference.md#open_config_issues).

`open_tour` opens the setup tour. `report_problem` opens the problem
report in your browser, filled in with your versions; it attaches no
log and sends nothing. `quit_kiwidesk` answers and then quits KiwiDesk, so
unsaved live changes go; it refuses while the Settings window holds
unsaved edits. All three are CLI only — Lua cannot call them.

### Language, Login, Updates and Screens

These change what General and Screens in Settings change. They are CLI
only too, and unlike other `set_*` commands each is saved at once:

- `set_language <code>` takes a language code such as `de`, or
  `system`; a wrong code answers with the list.
- `set_app_appearance <choice>` takes `system`, `light` or `dark`.
- `set_open_at_login <true|false>` answers with `state`: `on`, `off`
  or `requires_approval`, where macOS waits for your approval in
  System Settings. It fails while `kiwidesk service` opens KiwiDesk at
  login, and in a copy macOS runs from a temporary location.
- `set_install_updates_automatically <true|false>` fails in a copy a
  package manager updates, and while automatic checks are off.
- `shift_screens` makes the shift Screens offers for a screen boxed in
  by its neighbors, and answers with the screens it `shifted`; the
  list is empty where no screen is boxed in, and it fails where no
  shift helps. It moves the screens in
  macOS's own arrangement, and no command puts them back.

### Syncing Several Macs

**Sync across Macs** ([user guide](user-guide.md#keeping-several-macs-in-sync)) has
five commands, CLI only as well:

- `get_sync_status` returns the chosen `folder`, whether this Mac is
  `following` it, and a `status` with the values
  [get_config_status](lua-reference.md#get_config_status) lists for
  `sync`.
- `set_sync_folder <path>` chooses an existing folder, turns following
  on and starts syncing. An empty folder receives this Mac's
  configuration. A folder that holds a different one is left alone,
  and the reply's `status` is `changed_on_both`. A folder chosen again
  can also bring its changes to this Mac, as following does. One whose
  files are still downloading is followed once they are here; until
  then `status` is `folder_unavailable`. An empty path
  (`set_sync_folder ""`) forgets the folder. Paths resolve as above.
- `set_sync_following <true|false>` turns **Keep in sync
  automatically** on or off.
- `sync_from_this_mac` replaces the folder's configuration with this
  Mac's, and `sync_from_folder` replaces this Mac's with the folder's,
  as Compare and Copy does. Neither asks first. The replaced files go
  to the Trash, and both refuse while the Settings window holds
  unsaved edits. `sync_from_folder` answers what `restore_setup` does;
  its `init_lua` is `replaced`, or `removed` where the folder holds
  none.

### Adopting init.lua

`adopt_config` does what **Adopt into Visual Editor…** does, with no
confirmation: Settings takes over the settings, rules and shortcuts of
your `init.lua`, which stay in the file as comments
([Adopt](user-guide.md#adopt)). The reply's `left_out`
lists each shortcut it left out because the action already has one:
its `chord`, its `lua` and the `kept_chord`. A shortcut whose Lua
cannot be read back stays in the comments only. It refuses where Settings
already manages the configuration, while Settings holds unsaved edits,
and while `init.lua` has an error. With Sync across Macs on, the
change reaches your other Macs. CLI only — Lua cannot call it.

### Release Notes and Update Checks

`open_whats_new [version]` opens What's new on a release, and
`check_for_updates` checks for updates as Settings does. See
[open_whats_new](lua-reference.md#open_whats_new) and
[check_for_updates](lua-reference.md#check_for_updates).
:::

### Editing Shortcuts

`shortcut.list`, `shortcut.set <chord> <command> [argument…]` and
`shortcut.remove <chord>` read and write the saved shortcuts; a
write saves at once ([Shortcut verbs](lua-reference.md#shortcut-verbs)).

`shortcut.remove_sequence <leader>` removes a whole key sequence
([`shortcut.remove_sequence`](lua-reference.md#shortcutremove_sequence)).

`shortcut.set_sequence_key <leader> <path> <command> [argument…]`,
`shortcut.name_sequence_key <leader> <path> <name> [symbol]` and
`shortcut.remove_sequence_key <leader> <path>` build a key sequence
one key at a time, a path's keys comma-separated
([`shortcut.set_sequence_key`](lua-reference.md#shortcutset_sequence_key)):

```bash
kiwidesk shortcut.set_sequence_key ctrl+alt+space w,h focus left
kiwidesk shortcut.name_sequence_key ctrl+alt+space w Windows macwindow
kiwidesk shortcut.remove_sequence_key ctrl+alt+space w,h
```

:::unreleased
`null` as the symbol leaves the icon as it is, for a call that names
only the layer after it.

A JSON list in place of the arguments, in either verb, is the bound
command's argument list:
`kiwidesk shortcut.set ctrl+alt+h focus '["left"]'`.

After such a list, and at the end of the other shortcut verbs, a
layer's name edits that layer instead of the default one:
`kiwidesk shortcut.set h resize '["x", -50]' resize`.

`shortcut.restore_defaults [profile|every_profile]` puts the default
layer's shortcuts back
([`shortcut.restore_defaults`](lua-reference.md#shortcutrestore_defaults)).

### Editing Shortcut Layers

These edit the live profile's keybinding layers and save at once. They
are CLI only — a hand-written config has
[`define_layer`](lua-reference.md#shortcut-layers) — and refuse while
Settings holds unsaved changes:

- `layer.add <name> [icon]` adds a layer to every profile, with the
  shortcuts every layer starts with. Where the live profile leaves out
  a shared layer by that name, it joins that one again, which keeps
  its own icon, and `rejoined` in the reply is `true`.
- `layer.rename <name> <new-name>` renames it wherever it is shared,
  with the shortcuts and gestures that switch to it. `profiles` in the
  reply names the profiles that have it.
- `layer.set_icon <name> <icon>` takes an SF Symbol name or a short
  text; `""` removes the icon. A shared layer's icon changes for every
  profile that shares it; `profiles` in the reply names them.
- `layer.delete <name> [profile|every_profile]` deletes it with its
  shortcuts, its gestures and the shortcuts that switch to it, and
  turns off the gestures that switch to it, from the live profile
  (default) or every one. `still_in` in the reply names the profiles
  that keep it. Deleted from the last profile that has it, a shared
  layer is gone for good.

The default layer can be neither renamed nor deleted.
[`switch_layer <name>`](lua-reference.md#switch_layer) makes a layer
the active one.
:::

### Groups, App Rules, Windows and KiwiVision

`shortcut.list_groups` lists the shortcut groups a binding's `group`
can name: the built-in tokens and the groups your shortcuts make
([`shortcut.list_groups`](lua-reference.md#shortcutlist_groups)).

`app_rule.list`, `app_rule.set_space <app> <space>`,
`app_rule.remove_space <app>`, `app_rule.set_float <app> [title]`
and `app_rule.remove_float <app> [title]` change the app rules live
([App rule verbs](lua-reference.md#app-rule-verbs)).

:::unreleased
`app_rule.set_tile <app>` and `app_rule.remove_tile <app>` do the
same for the apps KiwiDesk never floats on its own.
:::

`app_rule.set_space` and `app_rule.remove_space` take an optional
`[title]` last
([`titled_app_rules`](lua-reference.md#titled_app_rules)).

`explain_window [window]` says why a window floats or tiles and
what would change it; `explain_app <bundle_id>` says what KiwiDesk
knows of an app whose window it does not list
([`explain_window`](lua-reference.md#explain_window)).

`list_windows [space]` returns every window's frame, screen and
visibility ([`list_windows`](lua-reference.md#list_windows)), and
`focus_window <window>` focuses one by its id
([`focus_window`](lua-reference.md#focus_window)). Pick one window
with `jq`:

```bash
kiwidesk list_windows | jq '.[] | select(.focused)'
```

Each `list_windows` entry, the `explain_window` answer and each
window `explain_app` lists carry the window's `title`, as
`get_state` has it:

```bash
kiwidesk list_windows | jq -r '.[] | "\(.id) \(.title)"'
```

`swap <window> [window]` swaps the focused window with the one an
id names, or two named windows, across Spaces and screens too, and
`swap <direction> <window>` swaps a named window with its neighbour
([`swap`](lua-reference.md#swap)); `swap_here <window>` brings
one into your slot instead ([`swap_here`](lua-reference.md#swap_here)).

`kiwivision.toggle [lens]`, `kiwivision.current`, the
`kiwivision.set_*` verbs, `kiwivision.define_lens <table>` and
`kiwivision.delete_lens <name>` reach KiwiVision and its lenses
([KiwiVision](lua-reference.md#kiwivision)). `kiwivision.current`
says whether KiwiVision is on, which lens is on, its settings and
every lens with why it cannot turn on.

### Command Table

| Category | Command | Arguments |
|---|---|---|
| Navigation | `focus` | `left\|right\|up\|down` |
| | `focus_window` | window id |
| | `swap` | `left\|right\|up\|down` |
| | `focus_space` | space id |
| | `focus_space_previous` / `focus_space_next` | — (the focused screen's order; past an end, see `set_focus_wrap`) |
| | `focus_space_back` / `focus_space_forward` | — (the Spaces you visited; see `set_space_history`) |
| | `move_to_space` | space id |
| | `move_to_space_and_follow` | space id |
| | `move_to_window` | window id, `before\|after\|join_before\|join_after` — puts the window directly next to that one, or into its column |
| | `move_to_window_and_follow` | window id, `before\|after\|join_before\|join_after` — the same, and goes to the window |
| | `focus_space_and_show_lineup` | space id, [lineup name] — goes to the Space and shows a lineup holding it |
| | `move_to_space_and_follow_lineup` | space id, [lineup name] — moves the window there and shows a lineup holding that Space |
| | `focus_desktop` | Desktop number, counted across every screen ([which count](spaces-and-desktops.md#how-desktops-are-numbered)) |
| | `move_to_desktop` | Desktop number, [space id] — moves the window there; you stay. `space id` names the Space it lands in |
| | `move_to_desktop_and_follow` | Desktop number, [space id] — moves the window there, switches with it and keeps keyboard focus on it. `space id` names the Space it lands in |
| | `move_space_to_display` | space id, screen number, fingerprint or name ([which number](lua-reference.md#move_space_to_display)) |
| | `pin_space_to_display` | space id, screen number, fingerprint or name ([which number](lua-reference.md#move_space_to_display)) |
| | `create_space` | space id, [mode] — see [`create_space`](lua-reference.md#create_space) |
| | `delete_space` | space id — see [Deleting a Space](#deleting-a-space) |
| Window | `make_floating` | — |
| | `make_tiled` | — |
| | `toggle_floating` | — |
| | `make_sticky` | — (sticky on every screen) |
| | `make_display_sticky` | — (sticky on its home screen only) |
| | `make_unsticky` | — |
| | `toggle_sticky` | — |
| | `toggle_display_sticky` | — |
| | `toggle_maximized` | — the focused tiled window fills its screen, bars hidden, until called again |
| | `pocket` | `[window]` — pockets the pocket window, takes it out onto this screen, or puts it back; with none marked, marks and pockets the focused window ([`pocket`](lua-reference.md#pocket)) |
| | `toggle_pocket_window` | — marks the focused window as the pocket window, floating it, or unmarks it, tiling it ([`toggle_pocket_window`](lua-reference.md#toggle_pocket_window)) |
| | `override_sticky_reach` | `on\|off\|auto` — pins the focused sticky window's Desktop reach against `sticky.set_desktop_reach` (`auto` clears the pin) |
| | `resize` | `x\|y`, delta (px) |
| | `center_floating` | — the focused floating window moves to the middle of its screen, at its size ([`center_floating`](lua-reference.md#center_floating)) |
| | `size_floating` | width, height (pt), or nothing — sizes the focused floating window, keeping its centre ([`size_floating`](lua-reference.md#size_floating)) |
| | `move_floating` | `x\|y`, delta (pt, positive y down) — moves the focused floating window, stopping at its screen's edge or a bar ([`move_floating`](lua-reference.md#move_floating)) |
| | `move_to_track` | `prev\|next` — move window to the adjacent track (track spaces) or column (scrolling spaces) |
| Launch | `focus_or_spawn` | app bundle id (e.g. `com.apple.safari`) — a repeat press while its window is focused cycles the app's windows |
| | `spawn_new` | app bundle id |
| System | `set_mode` | [space,] mode |
| | `set_mouse_resize` | `layout\|snap_back` |
| | `mouse.set_follows_focus` | true\|false (default `false`) — warp the pointer to the newly-focused window |
| | `set_gap_global` | size |
| | `set_gap_override` | space, size |
| | `set_min_window_size` | width[, height][, layout] in pt (default 300 × 300 every layout) |
| | `set_min_window_size_override` | space, width[, height] in pt — that Space's own minimum, whatever its layout |
| | `set_resize_step` | pt (default 50) — Grow/Shrink magnitude |
| | `reset_layout_sizing` | `[space\|all]` returns the active space's ratios, slot size and weights to what the profile set — or one space's, or every space's; structure stays |
| | `undo_layout` | takes back the active space's last arrangement change; fails with the reason when there is none or the space changed since |
| | `redo_layout` | makes the change `undo_layout` took back again |
| | `set_refusal_sound` | true\|false (default `false`) — add the system alert sound to a blocked action's pill, or to a refused `undo_layout` |
| | `set_desktop_cue` | true\|false (default `true`) — the plate naming the Desktop a `focus_desktop` lands on |
| | `set_space_transition` | `slide` (default) \| `show` \| `none` — how an explicit Space switch other than the scroll step shows itself: the plate slide, a plate naming the Space, or nothing |
| | `set_space_scroll_transition` | `slide` (default) \| `show` \| `none` — how the scroll Space step shows itself |
| | `set_space_slide_duration` | ms (150–1000, default 400) — the plate slide's pace |
| | `set_mode_cue` | true\|false (default `true`) — the plate showing the layout a `cycle_mode` lands on |
| | `set_space_history` | `per_screen` (default) \| `all_screens` — whose visits Space back and forward walk |
| | `set_swap_skips_cascade` | true\|false (default `true`) — swap from a pile targets the outside neighbor |
| | `set_float_placement` | `center` (default) \| `keep` — where a window lands when it toggles to floating or moves into a floating Space |
| | `set_float_size` | width, height (pt), or nothing to clear — the size a centred floating window takes ([`set_float_size`](lua-reference.md#set_float_size)) |
| | `sticky.set_desktop_reach` | true\|false — sticky windows follow you across macOS Desktops (needs the window-management bridge) |
| | `set_fallback_space` | space id ("" clears) — rehome target for the windows of a space that goes |
| | `set_space_icon` | space id, icon (SF Symbol\|emoji\|char; "" clears) |
| | `quit.set_layout` | `grid` (default) — how windows are spread on quit |
| | `quit.set_grid_target_depth` | 1–20 (default 5) — quit-grid density target (windows per cell before the grid grows) |
| | `get_state` | — (returns `{active_space, spaces, windows, away_windows, monitor_count, desktop, exec_running}`; `desktop` is the main screen's current Desktop; `away_windows` lists the windows on Desktops no screen shows, each with `id`, `app`, `bundle_id`, `space_id` and `desktop` (`nil` on a full-screen Space), and each space object carries its own `away_windows` ids, its screen's `display` id and whether it is `shown`) |
| | `reload_config` | — |
| | `version` | — (returns `{version, commit}`) |
| Profiles | `save_profile` | name (writes over an existing one, never the Starter; see [Profile Screen Setups](lua-reference.md#profile-screen-setups)) |
| | `load_profile` | name (see [Profile Screen Setups](lua-reference.md#profile-screen-setups)) |
| | `delete_profile` | name |
| | `set_default_profile` | name (this Mac's default for the connected screen count) |
| | `list_profiles` | — |
| | [`get_profile_status`](lua-reference.md#get_profile_status) | — (returns `{name, standard, isDirty}`) |
| | `bind_profile_to_desktop` | Desktop number, profile, screen fingerprints… (optional; scopes the binding to that setup) (fires when that Desktop becomes current on the main screen and the profile is saved for the connected screen count) |
| Diagnostics | [`get_layout_info`](lua-reference.md#get_layout_info) | — |
| | `list_monitors` | — (returns each screen's `id`, `name`, `frame`, `layout_frame`, `fingerprint` and `space_id`, the Space it shows; the full field list is [list_monitors](lua-reference.md#list_monitors)'s) |
| | `list_windows` | [space] |
| | `debug_log` | [message] |
| Animation | `animations.set_duration` | ms (50–1000) |
| | `animations.set_scroll_duration` | ms (50–1000); scroll-layout focus-shift duration |
| | `animations.set_on_scrolling` | true\|false (default true) |
| | `animations.set_on_window_resize` | true\|false (default true) |
| | `animations.set_on_window_swap` | true\|false (default true) |
| | `animations.set_on_relayout` | true\|false (default true) |
| | `animations.set_on_state_change` | true\|false (default true); floating, maximizing and pocketing |
| | `animations.set_on_expand` | true\|false (default true); the KiwiShelf expand on a Space switch |
| | `animations.set_expand_duration` | ms (500–2000, default 1000); the KiwiShelf expand's length |
| | `animations.set_on_reveal` | true\|false (default true); a hidden bar's reveal |
| | `animations.set_reveal_duration` | ms (150–800, default 400); a hidden bar's reveal length |
| | `animations.set_reduce_motion` | true\|false (default false); KiwiDesk's own Reduce Motion, in every profile |
| | `animations.set_size_policy` | smooth (default)\|mid_slide; size policy (#47, #593), Lua-only, not persisted |
| | `animations.set_size_rate` | Hz (1–120; 0 = per-tick default); throttles `smooth` size-sets both directions, Lua-only, not persisted |
| Scroll gestures | `scroll_gesture.set_natural_scrolling` | true\|false\|system, [`trackpad\|mouse`] (default `system` for both) |
| | `scroll_gesture.set_long_swipes` | true\|false (default `true`) |
| | `scroll_gesture.set_step_length` | mm (3–60, default 8) — finger travel per window of a long swipe, the first included; see [`scroll_gesture.set_step_length`](lua-reference.md#scroll_gestureset_step_length) |
| Sleep/Wake | `enable_wake_restore` | true\|false |
| | `set_wake_restore_delay` | ms |
| Drag | `drag.set_drop_zone_enabled` | true\|false (default `true`) |
| | `drag.set_ghost_enabled` | true\|false (default `false`) |
| | `drag.set_liquid_glass` | true\|false (default `true`) |
| Stack | `stack.promote` / `stack.demote` | — |
| | `stack.set_master_count` | n |
| | `stack.set_master_ratio` | 0.1–0.9 |
| | `stack.set_stack_position` | `top\|right\|bottom\|left` (default `right`; derives the stack's orientation) |
| | `stack.set_master_orientation` | `vertical\|horizontal` (default `horizontal`) |
| | `stack.set_new_window_placement` | placement¹ (default `first`) |
| | `stack.set_fill_when_alone` | true\|false (default true; off keeps the master zone even alone) |
| BSP | `bsp.set_strategy` | `longest_side\|alternating` (default `alternating`) |
| | `bsp.set_ratio_h` | 0.1–0.9 (side-by-side splits) |
| | `bsp.set_ratio_v` | 0.1–0.9 (stacked splits) |
| | `bsp.set_new_window_placement` | placement¹ (default `after_focused`) |
| Scrolling | `scroll.set_slot_size` | px, `"NN%"`, or `0` (auto) |
| | `scroll.set_anchor` | `center\|start\|end\|follow` (default `follow`) |
| | `scroll.set_orientation` | `horizontal\|vertical` |
| | `scroll.set_new_window_placement` | placement¹ (default `after_focused`) |
| | `scroll.set_fill_when_alone` | true\|false (default true; off keeps each slot at its size) |
| | `scroll.set_shared_tracks` | true\|false (default true; off gives every window its own column) |
| | `scroll.set_new_window` | `own_track\|focused_track` (default `own_track`) |
| Grid | `grid.set_type` | `dynamic\|rigid` |
| | `grid.set_fill_empty_cells` | true\|false |
| | `grid.set_split_direction` | `horizontal\|vertical` |
| | `grid.set_dimensions` | columns, rows (an upper bound, capped where a cell falls under `min_window_size`) |
| | `grid.set_auto_size` | true\|false (default `false`; dims from screen) |
| | `grid.set_new_window_placement` | placement¹ (default `last`) |
| Monocle | `monocle.set_orientation` | `horizontal\|vertical` |
| | `monocle.set_hide_style` | `stack\|park` (default `stack`; park hides unfocused windows at the stash corner) |
| | `monocle.set_new_window_placement` | placement¹ (default `first`) |
| Track | `track.swap` | `prev\|next` — swap the focused window's whole track, or Scrolling column or row, with the adjacent one |
| | `track.set_axis` | `vertical\|horizontal` (default vertical = columns) |
| | `track.set_limit` | n (0 = automatic; n>0 pins a cap and turns automatic off) |
| | `track.set_auto_tracks` | true\|false (default `true`) |
| | `track.set_new_window` | `own_track\|focused_track` (default `focused_track`) |
| | `track.set_new_window_position` | placement¹ (default `first`) — where within the new_window choice |
| Spawn | `set_new_window_placement_override` | space id, placement¹ (not track spaces — they follow `track.set_new_window`) |

:::unreleased
`sticky.set_desktop_reach` defaults to `false`.

`scroll.set_shared_tracks`, `scroll.set_new_window` and the
`join_before` and `join_after` of the `move_to_window` pair are new, and
`move_to_track` and `track.swap` work in a Scrolling space.
:::

`focus_spaces` takes one Space per argument; the form that names
a focus is [focus_spaces](lua-reference.md#focus_spaces).

:::unreleased
The Spaces as one JSON list may be followed by the Space that takes
the focus: `kiwidesk focus_spaces '["4","3"]' 3`.
:::

`define_lineup` takes a name, its cells as a JSON object and,
optionally, its options as one:

```bash
kiwidesk define_lineup Work '{"2/1":"mail","2/2#1":"4"}' '{"focus":"2/2#1"}'
```

`delete_lineup` takes the name. Both last the session; see
[define_lineup](lua-reference.md#define_lineup--delete_lineup).
`get_state` also returns `lineups` and `current_lineup`.

:::unreleased
`new_space` takes nothing and prints the new Space's name as `space`; see
[new_space](lua-reference.md#new_space). `focus_space_temporary` takes
nothing either and prints the Space it went to the same way; see
[focus_space_temporary](lua-reference.md#focus_space_temporary).

`new_lineup` takes nothing and prints the new lineup's `name` and
`cells`; see [new_lineup](lua-reference.md#new_lineup).

`set_new_space_mode` takes `bsp` (default), `stack`, `scrolling`,
`grid`, `monocle`, `track` or `floating`, the layout a Space made on
the fly starts with; see
[set_new_space_mode](lua-reference.md#set_new_space_mode).
:::

`focus_lineup` takes the name; `focus_lineup_next`,
`focus_lineup_previous` and `focus_lineup_last` take nothing
([focus_lineup](lua-reference.md#focus_lineup--focus_lineup_next--focus_lineup_previous--focus_lineup_last)).
`focus_space_or_lineup_last` takes nothing and reverts the last
switch, a Space or a whole lineup
([focus_space_or_lineup_last](lua-reference.md#focus_space_or_lineup_last)).

`scroll_gesture.set_step_distance` is retired and fails naming
`scroll_gesture.set_step_length`.

The defaults of `set_space_slide_duration`,
`animations.set_expand_duration` and `animations.set_reveal_duration`
are the Medium speed's
([Animation Cascade](lua-reference.md#animation-cascade)).

`animations.set_on_reveal` is new; see
[animations.set_on_reveal](lua-reference.md#animationsset_on_reveal).

`toggle_maximized` also takes `height|width`, then an optional share
from 0.1 to 1 and `center|in_place`: the window fills that axis at a
share of the other. `maximize.set_share <height|width> <share>
[shape]` and `maximize.set_anchor <center|in_place> [shape]` set what
a press without them takes on a screen of that shape, or on every
shape (`laptop|widescreen|ultrawide|super_ultrawide|portrait`;
[`toggle_maximized`](lua-reference.md#toggle_maximized)).

`maximize.set_follow_focus true|false` (default `false`) makes a new
Maximize move with focus instead of ending
([`maximize.set_follow_focus`](lua-reference.md#maximizeset_follow_focus)).

`maximize.set_share_override <space> <height|width> [share]` and
`maximize.set_anchor_override <space> [center|in_place]` set one
Space's own values over its screen shape's; leaving the value out
clears it
([`maximize.set_share_override`](lua-reference.md#maximizeset_share_override)).

Every share argument also takes a length in points, `1100pt`
([`toggle_maximized`](lua-reference.md#toggle_maximized)).

`toggle_maximized` takes a floating window too, whole or along one
axis, and puts it back at the frame it had
([`toggle_maximized`](lua-reference.md#toggle_maximized)).

`monocle.set_maximize_windows true|false` (default `false`) makes
every Monocle window fill the screen with no gaps while the bars read
Hidden
([`monocle.set_maximize_windows`](lua-reference.md#monocleset_maximize_windows)).

`toggle_tiling [space]` turns a Space's tiling off and back on, and
`set_tiling <true|false> [space]` sets it; the windows stay where
they are while it is off. `set_tiling_start_global <true|false>`,
`tiling.set_start <true|false|null> [space]`,
`tiling.set_off_hides_borders <true|false>` and
`tiling.set_off_hides_bars <true|false>` set where Spaces start and
what a Space with tiling off hides
([`toggle_tiling`](lua-reference.md#toggle_tiling)).

`center_floating` moves the focused floating window to the middle of
its screen at its size
([`center_floating`](lua-reference.md#center_floating)).
`move_floating` moves it by a delta in points and a held key glides
([`move_floating`](lua-reference.md#move_floating)).

`pocket_app` takes an app bundle id: the app's own pocket window
out or away, or a new window of the app opened there
([`pocket_app`](lua-reference.md#pocket_app)).
`toggle_pocket_window` takes an optional window id, marking or
unmarking that window instead of the focused one.

`stack.toggle_stack_position [space]` moves a space's stack zone
to the opposite side (left ↔ right, top ↔ bottom) on the macOS
Desktop its screen shows now, the focused space when no id is
given. The flip lasts for the session and is no setting; what ends
it, and the `stack_position` that `get_state` reports, are in the
[Lua reference](lua-reference.md#stacktoggle_stack_position).

`gesture.bind <input> <keys> <action>` binds a mouse or trackpad
input held with keys — `drag`, `hover_move`, `wheel`, `swipe2`,
`tap4` and the rest of the
[Gesture inputs](lua-reference.md#gesture-inputs) — to a family
(`focus|walk|swap|display|track|space|layout`), `move|resize` or Lua, and
`gesture.unbind <input> <keys>` turns one off, a default included;
`""` holds no keys
([`gesture.bind`](lua-reference.md#gesturebind)).
`modifier_drag.set_move`, `modifier_drag.set_resize` and
`trackpad_gesture.bind` are retired and fail naming
`gesture.bind`.

:::unreleased
A table of directions goes as JSON text, as every table argument
does ([Commands](#commands)).
:::

`scroll_gesture.set_pan` and `scroll_gesture.set_space_step` are
retired and fail naming `gesture.bind`.

The argument after those names the keybinding layer the binding is
on, `default` when it is left out:
`gesture.bind <input> <keys> <action> [layer]` and
`gesture.unbind <input> <keys> [layer]`.

:::unreleased
`gesture.restore_defaults <mouse|trackpad>` puts that device's default
gestures back
([`gesture.restore_defaults`](lua-reference.md#gesturerestore_defaults)).
:::

`get_state`'s window objects carry `pocket`: `"pocketed"` or
`"out"` for the [pocket](lua-reference.md#pocket)'s window, `null`
for every other.

`set_focus_wrap` takes `off`, `this_screen` or `all_screens`
(default `all_screens`): what `focus <direction>` does at the
last window that way in every layout — stop, wrap within the
screen, or continue onto the next screen
([Lua reference](lua-reference.md#set_focus_wrap)). It replaces
`scroll.set_wrap_focus`, `monocle.set_wrap_focus` and
`track.set_wrap_focus`, which now fail naming it. It also decides
whether `focus_space_previous` / `focus_space_next` wrap
([Lua reference](lua-reference.md#focus_space_previous--focus_space_next)).

`set_min_window_size`'s layout is `stack`, `grid`, `track`,
`bsp`, `scrolling` or `floating`, and without one it sets every
layout ([Lua reference](lua-reference.md#set_min_window_size)).
The starter setup seeds every layout from the main screen's
width instead of the 300 × 300 default.
`set_min_window_size_override` gives one Space a value that
replaces its layout's
([Lua reference](lua-reference.md#set_min_window_size_override)).

Grid: `grid.set_column_weight` and `grid.set_row_weight` take a
track number (from 1) and a positive weight, `1` being an equal
share; each has a `_override` sibling taking a space id first
([Lua reference](lua-reference.md#gridset_column_weight)).

`set_space_cue`, `animations.set_on_space_change` and
`animations.set_space_change` are refused, naming
`set_space_transition`; `animations.set_space_change_duration` is
refused, naming `set_space_slide_duration`; and
`set_space_switch_liquid_glass` is refused, since the Space
slide's plates follow KiwiHub's glass.

`stack.set_overflow_style`, `track.set_overflow_style` and their
`_override` siblings are refused, since a Stack zone or Track
track scrolls the windows that do not fit
([When windows no longer fit](lua-reference.md#when-windows-no-longer-fit)).

`animations.set_on_monocle_focus` and
`animations.set_monocle_flip_duration` are refused, since a
Monocle focus change is a raise and plays no flip.

`mouse.set_hover_focus` takes `true|false` (default `false`):
focus and raise the window the pointer comes to rest on.
`mouse.set_hover_focus_delay` takes milliseconds, `0` or more
(default `200`): how long the pointer rests first.

`focus_or_spawn` was `pull_or_spawn`; the old name is refused,
naming the new one.

`cycle_mode` (System) takes `prev` or `next` (default) and
moves the focused Space to the next layout in its cycle list;
`set_mode_cycle` sets that list. See
[cycle_mode](lua-reference.md#cycle_mode).

`kiwihub.show` takes `windows`, `shortcuts` or `view` and opens
KiwiHub on that side, so a launcher reaches it without a shortcut;
any other side is refused, naming the sides it takes. See
[kiwihub.show](lua-reference.md#kiwihubshow).

:::unreleased
It also takes `spaces`, the Spaces side; the old name `desktops` is
refused.

It takes `clipboard` too, while the clipboard history is on.
:::

`kiwihub.show_last_app` opens the window switcher on the app of
the window you used last. See
[kiwihub.show_last_app](lua-reference.md#kiwihubshow_last_app).

`kiwihub.set_key` takes a built-in KiwiHub key (`up`, `down`,
`page_up`, `page_down`, `left`, `right`) and a combo, and makes the
combo a second key for it while KiwiHub is open; no combo clears it.
See [kiwihub.set_key](lua-reference.md#kiwihubset_key).

It also takes `open_space`, `leave_space`, `pick_up` and
`follow`, the Spaces side's own keys.

:::unreleased
`follow_lineup` is one more of them.

`kiwihub.set_side` takes a side and `true` or `false`, and turns
that side of KiwiHub on or off. See
[kiwihub.set_side](lua-reference.md#kiwihubset_side).

`kiwihub.set_side_order` takes KiwiHub's sides in the order **Tab**
steps through them: `kiwidesk kiwihub.set_side_order spaces
windows`. See
[kiwihub.set_side_order](lua-reference.md#kiwihubset_side_order).

`kiwihub.set_space_parts` takes `icon`, `layout` or both, and sets
what a Space's row on the Spaces side shows before its ID:
`kiwidesk kiwihub.set_space_parts icon layout`. With none it shows
the ID alone. See
[kiwihub.set_space_parts](lua-reference.md#kiwihubset_space_parts).

`space_overview.show` opens the Space overview, or closes it when it
is open. See [space_overview.show](lua-reference.md#space_overviewshow).

`space_overview.open_permission` opens macOS's Screen Recording request
or its System Settings page, and answers whether live window previews
are on. Only the user can allow them there. See
[space_overview.open_permission](lua-reference.md#space_overviewopen_permission).

`space_overview.set_space_size` takes points or a percentage:
`kiwidesk space_overview.set_space_size 60%`.
`space_overview.set_show_names` takes `true` or `false`, and
`space_overview.set_screens` takes `all` or `pointer`. See
[space_overview.set_space_size](lua-reference.md#space_overviewset_space_size).

`kiwihub.set_window_rule` takes an app, `list`, `more` or `never`,
and optionally a part of a title, and puts the windows in the window
switcher's list, under **More windows**, or leaves them out:
`kiwidesk kiwihub.set_window_rule com.apple.finder more`.
`kiwihub.remove_window_rule` takes the app and, for a titled rule, the
same title. See
[kiwihub.set_window_rule](lua-reference.md#kiwihubset_window_rule--kiwihubremove_window_rule).

`clipboard.switch_history` takes `true` or `false` and turns the
clipboard history on or off; **off deletes it, favorites and key
included**.
`clipboard.clear_history` deletes a range of it: `kiwidesk
clipboard.clear_history today`, or `kiwidesk clipboard.clear_history
custom false 2026-12-01 2026-12-07`. Both answer before they are done,
and `clipboard.current` says how it stands. The `clipboard.set_*`
settings are saved at once, unlike most others, and
`clipboard.set_remove_after` and `clipboard.set_history_limit` **delete
what a shorter time or a smaller limit no longer keeps**, without
asking. See
[clipboard.switch_history](lua-reference.md#clipboardswitch_history).
:::

`gather` (Launch) takes an app bundle id and moves every window of
that app into the Space you are on; it never launches the app, and
an app with nothing to move answers with an error. See
[gather](lua-reference.md#gather).

`move_here` (Launch) takes an app bundle id and optionally a piece
of window title, and moves that app's most recently focused window
not yet here into the Space you are on and focuses it — a
minimized one only once no open one is left; an app with no window
is opened. See [move_here](lua-reference.md#move_here).

:::unreleased
Both leave a window on a macOS Desktop no screen shows where it is,
and answer with an error when no other window is left to move.
:::

`run_shortcut` (Launch) takes the name of one of your Apple
Shortcuts and runs it, as `shortcuts run` does, without waiting
for it to finish (`kiwidesk run_shortcut "Start Meeting"`). A name
the Shortcuts app does not list answers `unknown shortcut: <name>`.
`kiwidesk mcp` sends it only through `run_destructive`, and
`shortcut.set` does not bind it. See
[run_shortcut](lua-reference.md#run_shortcut).

`get_state`'s space objects carry `display` and `shown`, and
`list_monitors`' entries `space_id`, so a bar groups each screen's
Spaces, empty ones included, from one reply. See
[get_state](lua-reference.md#get_state).

```bash
kiwidesk get_state | jq '.spaces | group_by(.display)
  | map({display: .[0].display, spaces: map({id, shown})})'
```

`set_display_areas` (Navigation) takes a screen, then `side_by_side`
or `stacked` and one size in points per area, and splits that
screen into areas; with the screen alone it makes it whole again
(`kiwidesk set_display_areas 1 side_by_side 1720 1720`).
`set_display_area_name` takes an area key and a name ("" clears
it). On a split screen `move_space_to_display` and
`pin_space_to_display` also take an area key or an area's name,
`get_state`'s space objects carry `area`, the key of the area each
sits in, and `list_monitors`' entries `areas`, one per area with its
key, name, rect and `space_id`. See
[set_display_areas](lua-reference.md#set_display_areas) and
[get_state](lua-reference.md#get_state).

An area is also named `"N#id"`, Screen N's area `id`, as
`areas[].numbered_key` prints it.

`areas[].slot` prints its full key, `"C/N#id"`, which a lineup's
cells take.

`move_to_space`, `move_to_space_and_follow`, `make_floating`,
`make_tiled` and `toggle_floating` take an optional last
argument, a window `id` from `get_state`: they then act on that
window rather than the focused one, and refuse an id no managed
window carries (`kiwidesk make_floating 4711`).

:::unreleased
`move_to_space_and_follow_lineup` takes the same window `id`, after
the lineup's name. Ahead of an id, an empty string leaves the lineup
out: `kiwidesk move_to_space_and_follow_lineup mail "" 4711`.

`move_to_window` and `move_to_window_and_follow` take it after the
side: `kiwidesk move_to_window 1234 after 4711`.
:::

`move_to_desktop` and `move_to_desktop_and_follow` take the same
window `id`, after the space id. Ahead of an id, an empty string
leaves the space out: `kiwidesk move_to_desktop 3 "" 4711`. The id
may be one `get_state` lists under `away_windows`. Neither moves a
full-screen window or a pocket window, named or focused. A named Space
has [limits with *Displays have separate Spaces* off](lua-reference.md#move_to_desktop).

:::unreleased
A pocket window that is out of the pocket does move.
:::

`new_window` and `close_window` take the same optional window
`id`. `new_window` presses that window's app's **File ▸ New
Window**; `close_window` presses the window's close button. Both
reach another app through Accessibility, so `success` means the
press was asked for: an app with no such item, or a window with no
close button, is refused by a pill on screen, not in the reply —
see [Opening and Closing Windows](lua-reference.md#opening-and-closing-windows).

:::unreleased
`minimize_window` takes the same optional id, `unminimize_window` needs
one, and `quit_app`, `hide_app` and `unhide_app` take an app's bundle id:
`kiwidesk quit_app com.apple.Music`.
:::

:::unreleased
`set_mode_cycle`, `set_space_history`, `set_focus_wrap`,
`set_float_automatically`, `gesture.bind`, `gesture.unbind`,
`gesture.restore_defaults`,
`scroll_gesture.set_natural_scrolling`,
`scroll_gesture.set_long_swipes`, `tiling.set_off_hides_borders` and
`tiling.set_off_hides_bars` take `profile` or `shared` last: the loaded
profile alone, the default, or every profile without its own value.
A `shared` value the loaded profile's own outranks prints a note on
stderr
([profile or shared](lua-reference.md#profile-or-shared)).
:::

The `scroll_gesture.*` commands set the scroll gestures; see
[Gestures](lua-reference.md#gestures).

`scroll_gesture.set_natural_scrolling` takes `system`, the default,
which follows macOS's own Natural scrolling
([`scroll_gesture.set_natural_scrolling`](lua-reference.md#scroll_gestureset_natural_scrolling)).

`animations.set_on_expand` and `animations.set_expand_duration` set
the KiwiShelf expand on a Space switch, and
`animations.set_on_reveal` and `animations.set_reveal_duration` a
hidden bar's reveal; see
[animations.set_on_expand](lua-reference.md#animationsset_on_expand-animationsset_expand_duration).

Both durations refuse `0` and below with `a duration must be above
0; …`, naming the `set_on_*` verb that turns the motion off.

`animations.set_on_shelf` and `animations.set_shelf_duration` are
retired and fail naming their replacements.

`animations.set_reduce_motion` (true|false) is the Off of Settings'
speed preset: motion drops in every profile and the lengths are
kept; it changes the running value only
([animations.set_reduce_motion](lua-reference.md#animationsset_reduce_motion)).

`animations.set_on_peek` (true|false, default true) turns the bars'
peeks instant; see
[animations.set_on_peek](lua-reference.md#animationsset_on_peek).

`make_auto` is retired: it fails with `make_auto was retired —
use make_tiled`, and `make_tiled` does its job. `make_tiled`, and
`toggle_floating` towards tiled, fail on a window that detection
or a float rule floats
([`make_tiled`](lua-reference.md#make_tiled)).

A float rule's window is the exception
([`make_tiled`](lua-reference.md#make_tiled)).

`set_float_placement` replaces `set_float_nudge`: a saved setting
that had the nudge off becomes `keep`, and a call to
`set_float_nudge` fails naming its replacement.

`drag.set_corner_radius` fails naming `border.set_corner_style`.

The drag markers' look is fixed: for the ghost and the drop zone
alike, `_border`, `_border_color`, `_border_alignment`,
`_border_width`, `_fill` and `_fill_color` fail with a message
starting `<verb> was retired: the drag markers' look is fixed`,
and the ghost is off for a fresh setup.

`bind_profile_to_desktop` files a profile per screen count on a
Desktop ([Lua reference](lua-reference.md#bind_profile_to_desktop)).

Screen fingerprints after the profile, as `list_monitors` prints
them, scope the binding to that one screen setup ([Lua
reference](lua-reference.md#bind_profile_to_desktop)).

`list_monitor_sets` prints the stored screen setups in the order
Settings lists them: the connected one first, then by screen count,
then by the screens' names.

`set_default_profile` takes a screen count after the name
(`kiwidesk set_default_profile Desk 1`), and a blank name clears
that count's default (`kiwidesk set_default_profile "" 2`);
`list_profiles` and
`list_monitor_sets` report screen counts
([Lua reference](lua-reference.md#save_profile-load_profile-delete_profile-set_default_profile)).

`forget_monitor_set` takes every screen fingerprint of one stored
screen setup, as `list_monitor_sets` prints them
(`kiwidesk forget_monitor_set "Built-in Retina Display:1512x982"
"BenQ GW2480:1920x1080"`). A refusal prints its `reason` code,
writes the reason to stderr and exits 1
([Lua reference](lua-reference.md#list_monitor_sets-forget_monitor_set)).

:::unreleased
`claim_monitor_set` gives a stored or the connected screen setup to a
profile, named first
(`kiwidesk claim_monitor_set Desk "BenQ GW2480:1920x1080"`). The reply
names the profile that lost it, and a setup no profile holds is
refused ([Lua reference](lua-reference.md#claim_monitor_set)).
:::

:::unreleased
[`unpin_space <space>`](lua-reference.md#unpin_space) takes a
Space's screen pin away, and
[`reset_space_overrides <space> [layout]`](lua-reference.md#reset_space_overrides)
drops its own layout values.
[`rename_profile <name> <new>` and `copy_profile <name> <new>`](lua-reference.md#rename_profile-copy_profile)
rename or copy a saved profile, and
[`unbind_profile_from_desktop <desktop> [count | screen…]`](lua-reference.md#unbind_profile_from_desktop)
removes a Desktop's bindings.
[`kiwivision.rename_lens <lens> <new>`](lua-reference.md#kiwivisionrename_lens)
renames a saved lens.
:::

¹ placement: `first\|last\|before_focused\|after_focused`

`reset_layout_sizing` clears what `resize` accumulated on the
active space — or the space named, or every space for `all` —
the session layer and the stack and track weights — so it
lands on what its profile authored (an override's size field
stays; the global only where nothing was authored), and leaves
structure alone
([Lua reference](lua-reference.md#reset_layout_sizing)).

A named space, or the active one, resets on the Desktop its screen
shows; `all` resets every Desktop. It also clears the length a
grow along a run kept.

Every layout global has a per-space `_override` twin (e.g.
`bsp.set_ratio_h_override`, `scroll.set_slot_size_override`) that
takes a leading `space id, value` and shadows the global for that
space only.

`resize` adapts to the active layout and is per-axis (#56). A
floating focused window resizes itself directly in any mode
(width for `x`, height for `y`, floored at `min_window_size`),
splitting the delta between both edges and pinning one that is
already against the screen edge or a top bar (#1091). "Floating" is
the effective float (#1184): the window's own flag, or any window
in a floating-layout space, which places nothing.

That floor is Floating's `min_window_size` on the axis
resized, whatever layout the window's space uses.

A floating window's `resize` and `move_floating` run to the screen's
visible edge; a bar on the top edge stops them, a bottom or side bar
does not (#3163).

A focused window in native full screen is refused ahead of every layout,
whatever its float state, with `the focused window is
fullscreen` (#1298): nothing is written and no neighbour moves;
the pill and sound rule below apply to it as to the monocle
reply.
For tiled windows: in BSP, `x` moves the side-by-side split
ratio and `y` the stacked one, independently, each in the
direction that grows the *focused* window's region (#122). In
stack (#67, #222), the split axis (`x` for a left/right stack
zone, `y` for top/bottom) moves the master/stack split in the
direction that grows the *focused* window; the focused zone's
own axis grows that window's share of its zone (session-scoped
weights, reset on relaunch). An axis matching neither fails with
the cue, so a master zone lined up *along* the split axis has no
reachable per-window shares (accepted — see
[design decisions](design-decisions.md)). Scrolling resizes the
slot along its own scroll axis for either `x` or `y`. In a track
space the axis across the tracks resizes the focused window's
track, the axis along them its share within the track (#128;
session-scoped weights too). Monocle replies "not supported" —
that failure flashes a pill on the focused window
whatever issued it, and adds the system alert sound when
`set_refusal_sound` is on (default off) and a hotkey was what
fired: a CLI or IPC caller reads the error reply and never hears
one.

:::unreleased
For a window that shares its Scrolling column, the axis across the scroll
direction resizes it within the column instead.
:::

In grid (#763), `x` moves the edge the focused cell shares with
the next column (the previous one for the last column) and `y`
the same for rows, writing session-scoped column and row
weights.

Along a run's scroll direction a grow pushes its neighbour into
the run instead of stopping at its minimum
([Lua reference](lua-reference.md#resize)).

### Deleting a Space

`delete_space` succeeds whether or not the removal lasts.

`kiwidesk delete_space 5 profile` also removes the Space from
the live profile's file, and `kiwidesk create_space 7 profile`
adds one there; the scope is the command line's confirmation.
Both refuse a Space `init.lua` or a built-in layout declares,
naming it. A Space made any other way is temporary — see
[`create_space`](lua-reference.md#create_space).

When the space is still declared somewhere, the response says
where:

```json
{"status": "success",
 "data": {"declared_in": ["profile:Work", "init.lua"]}}
```

`declared_in` names every source that re-creates the space on the
next config load — what each means is under
[`delete_space`](lua-reference.md#delete_space) — and is absent
when none does. The JSON goes to stdout as always; the CLI adds
one line per source on stderr, so stdout carries nothing new:

```
removed from the live layout but still in saved profile "Work" — delete it with scope profile to remove it there too
still composed by the built-in "Developer" standard — save a profile to make this durable
still created by init.lua — remove the call that creates it
```

### Applying Ignore Rules

`ignore_rules` is declarative config, not a session command. Edit
`ignore_rules = { "bundle.id" }` in `init.lua`, then
apply it with:

```sh
kiwidesk reload_config
```

For GUI-managed setups, put the array at the root `ignore_rules`
key in `gui.json` and reload the same way. Matching apps
disappear from KiwiDesk state and emit no window events. Removing
an id and reloading makes its windows manageable again.

Those declarations are the global base. A profile JSON may carry a
sparse `ignore_rules` object: `true` adds an id and `null` removes an
inherited one while that profile is active. `load_profile` applies the
resolved rules immediately over either a Lua- or GUI-owned base.

## Event Stream

External tools subscribe over the same socket:

```sh
kiwidesk subscribe                          # all events
kiwidesk subscribe space_change layout_change
```

Each event is one JSON line:

```json
{"event": "space_change",
 "data": {"space_id": "3", "mode": "bsp",
          "window_count": 4}}
```

Events: `space_change`, `layout_change`, `focus_change`,
`monitor_change`, `desktop_change`, `window_created`,
`window_destroyed`, `window_moved_to_space`, `layer_change`.

`lineup_change` joins them. Switching to what is already shown
fires no `space_change` ([Events](lua-reference.md#events)).

`look_change` is an event too.

Give no arguments and you get every event; give arguments and
the filter is honoured exactly. An argument that names no event
is dropped, and the subscription still succeeds — so the
confirmation line lists what was dropped:

```json
{"status": "success", "data": {"unknown": ["space_chnage"]}}
```

A non-string argument is dropped the same way and appears there
as `<non-string>`. The same names, truncated after the first few,
go to the application log (viewable in Console.app).

Subscribe to nothing *but* unrecognised names and the stream
stays silent: an empty filter is not the same request as no
filter.

The stream ends when the app quits. Add `--reconnect` to keep it
across a quit and relaunch: it waits for the app, subscribes again
with the same names, and notes on stderr that events in between
were missed. Each reconnection prints the confirmation line again.

```sh
kiwidesk subscribe --reconnect space_change
```

A stream whose reader goes away — `kiwidesk subscribe | head -1`
once `head` has its line — ends with exit code 1, with or without
`--reconnect`. Any command whose app quits before the request is
sent fails with `sendFailed` and exit code 1.

Every window event carries `bundle_id` — the stable identity
key (the one app rules and `focus_or_spawn` match on) — next to
the locale-dependent display `app` name. It is JSON `null` for
unbundled processes; the Lua callback receives it as the
trailing positional argument, `""` when unknown.

`focus_change` data carries `window_id`, `app`, `bundle_id`,
**and** `title` — but the Lua callback receives only
`window_id, app, bundle_id` positionally, so the window title
is available on the socket stream but not to a Lua handler:

```json
{"event": "focus_change",
 "data": {"window_id": 4711, "app": "Ghostty",
          "bundle_id": "com.mitchellh.ghostty",
          "title": "~/src — zsh"}}
```

The window lifecycle events fire even when focus does not
change:

```json
{"event": "window_created",
 "data": {"window_id": 4711, "app": "Ghostty",
          "space_id": "2", "reason": "new",
          "bundle_id": "com.mitchellh.ghostty"}}
{"event": "window_destroyed",
 "data": {"window_id": 4711, "app": "Ghostty",
          "space_id": "2", "reason": "closed",
          "bundle_id": "com.mitchellh.ghostty",
          "desktop": null}}
```

`window_created` carries the space the window was placed in
(`app_rules` included); `window_destroyed` carries the space
the window disappeared from — its own space, even when that
space is not active.

These events track the *visible window set*, not app
lifecycle; the `reason` field says why the set changed:

- `window_created` — `new` (a genuinely new window),
  `returned` (back from another macOS Desktop, from an app
  that was unhidden, or from a session restore), `restored`
  (deminiaturized).
- `window_destroyed` — `closed` (a real close), `minimized`
  (only minimized; it will come back as `restored`),
  `hidden` (its app was hidden, with ⌘H or by hiding itself
  as its last window closed, and the window comes back as
  `returned` — or KiwiDesk stopped managing a window, an app's
  shadow window it had tracked),
  `vanished` (the window is on a
  macOS Desktop no screen is showing; it returns as
  `returned`). A `vanished` payload also carries `desktop`,
  the number of the Desktop holding the window, counted across
  every screen ([which count](spaces-and-desktops.md#how-desktops-are-numbered)), where the Desktop can be read; every other reason —
  and a Mac without SkyLight — sends `null`.

:::unreleased
Quit an app and each of its windows that had already left as
`hidden`, `vanished` or `minimized` sends one more
`window_destroyed`, with `reason: closed`. A window that was on
another Desktop when KiwiDesk started, or hidden since before
KiwiDesk restarted, sends it too, with no earlier event. `space_id`
is the space the window left, or `null` for one in no space, such as
a minimized or pocketed window.
:::

`window_created` also reports `existing`: a window that was
already open when KiwiDesk began managing it — every window found
when KiwiDesk starts, and, where macOS reports windows opening, a
window it adopts later that macOS did not report opening just
then, such as one it lost track of and finds again:

```json
{"event": "window_created",
 "data": {"window_id": 4702, "app": "Ghostty",
          "space_id": "2", "reason": "existing",
          "bundle_id": "com.mitchellh.ghostty"}}
```

`restored` wins over `returned`, which wins over `existing`; `new`
is everything else, KiwiDesk's own windows included. A pocketed
window that comes back after its app was hidden, or after KiwiDesk
restarted, is `returned`. Where KiwiDesk has to wait for macOS to
report the window opening, the event can follow the window's
`focus_change` by up to half a second; it always comes before that
window's `window_destroyed`. Where macOS reports windows opening,
a window a Desktop switch reveals that KiwiDesk never placed is
`existing`. More reasons may be added, so match the ones your
consumer handles.

A window re-shown after a `closed` destroy — an app whose close
hides the window and shows the same one again — is placed like a
new window; `returned` is a Desktop return, an unhide or a
session restore.

Its `window_created` reason is `new`, sent at once. Any other
window macOS reported opening while KiwiDesk was running, and
that it adopts or shows again later, is `existing`, also at once.

A macOS Desktop switch thus fires a burst of `vanished`
destroys and a burst of `returned` creates — filter on
`reason` to ignore them. The reason is read off the
WindowServer: a window it still hosts on an unshown Desktop is
`vanished`, one it hosts nowhere is `closed`, whenever the
destroy lands. A window closed *while its Desktop is off-screen*
and its app keeps running is reported `closed` when KiwiDesk next
reads the Desktops — at the next Desktop switch, or within about
five seconds while any window is away — so a consumer sees two destroys for that
window, `vanished` then `closed`, and refreshing on
`desktop_change` remains the safe pattern.

A `move_to_desktop_and_follow` that switches Desktop reports its
window `vanished` whatever the WindowServer hosts it on, where it
answers. `desktop` names the Desktop you sent it to, which may
already be on screen when the event fires.

`window_moved_to_space` fires when a window moves to another
space through `move_to_space` with or without follow, a drop
on the Space Bar, gather, a KiwiHub Move here, or a drag onto
another screen — the live crossing emits as the membership
moves, so a drag pulled back before release emits once per
crossing. A
`move_to_desktop` onto a Desktop that lives on **another
screen** emits it too: the window joins the space that screen
shows
([#1010](https://github.com/KiwiCanopy/KiwiDesk/issues/1010)).
`move_to_desktop` with a **named Space** emits it as well when
that Desktop is the one its screen is already showing —
`to_space_id` is the Space you named. When the Desktop is hidden
there is no `window_moved_to_space` at all: the window is
reported `vanished` and comes back with `window_created`,
`reason: returned`, already in the named Space
([#1150](https://github.com/KiwiCanopy/KiwiDesk/issues/1150)).

:::unreleased
`move_to_window` and `move_to_window_and_follow` emit it too where the
window comes from another space.
:::

A window already on a hidden Desktop was reported `vanished` when it
left, so a move emits nothing until it reaches a Desktop on screen,
where it comes back with `window_created`, `reason: returned`.

Bulk reassignments (profile load, session restore) stay silent:

```json
{"event": "window_moved_to_space",
 "data": {"window_id": 4711, "app": "Spotify",
          "from_space_id": "1", "to_space_id": "3",
          "bundle_id": "com.spotify.client"}}
```

`desktop_change` fires when the visible Desktop changes on any
screen — a swipe, Mission Control, or a `focus_desktop` /
`move_to_desktop_and_follow` command; its data carries the 1-based
Desktop number now current on the screen that switched, counted
across every screen ([which count](spaces-and-desktops.md#how-desktops-are-numbered)), the
screen that switched, and the active profile.

The screen is `screen`, its Screen N, the number a screen argument
takes, and `main` says whether it is the main screen. Test `main`,
not `screen`, for the main screen:

```json
{"event": "desktop_change",
 "data": {"desktop": 2, "screen": 1, "main": true,
          "profile": "Creator Studio"}}
```

`desktop_change` fires once KiwiDesk has read the arriving
Desktop's windows, after that switch's `vanished` and `returned`
bursts, so a state query sent on it sees them — save an app slow
to answer, whose windows follow within a few seconds
([#2347](https://github.com/KiwiCanopy/KiwiDesk/issues/2347)).
Switches in quick succession deliver their events in order, after
the last one's windows are read.

With "Displays have separate Spaces" on, each screen switches
Desktops on its own, so watch `screen` to tell them apart:
only a switch on the main screen (`main: true`) selects a
profile. A secondary screen's swipe reports its Desktop and
moves that screen onto the Space its arriving Desktop should
show — which emits `space_change` too when that screen is the
one holding the active Space. With the
option off, or with a single screen, `main` is always `true`.

`layer_change` fires when the active keyboard layer changes —
a `switch_layer` call, a config reload returning you to
`default`, a profile switch — and never when a switch names the
layer already active. It carries the previous and the new layer
names, `default` included:

```json
{"event": "layer_change",
 "data": {"from_layer": "default", "to_layer": "resize"}}
```

`lineup_change` fires when the
[lineup shown now](lua-reference.md#focus_lineup--focus_lineup_next--focus_lineup_previous--focus_lineup_last)
changes, to none included; a Space or lineup verb's switch fires it
after its own `space_change`, or alone where that switch fires none;
any other change of the Spaces shown, such as a
`move_space_to_display`, may fire it first.
It carries the lineup's `name` (`null` for none), its
`cells`, each slot key to its Space (`{}` for none), and the
focused Space's `space_id`:

```json
{"event": "lineup_change",
 "data": {"name": "Work", "cells": {"2/1": "mail", "2/2#1": "4"},
          "space_id": "4"}}
```

A `focus_spaces` call that leaves the lineup shown now as it was
fires none; see
[`lineup_change`](lua-reference.md#events) for reading every Space
on screen.

`look_change` fires when the look on screen changes: by a look or
palette pick, a Save in Settings, a setter, a profile switch or a
reset. It carries the `name`, `worn`, `style` and `colors` of
[`look.current`](lua-reference.md#lookcurrent), so a listener can
paint itself from the event alone:

```json
{"event": "look_change",
 "data": {"name": "Glass", "worn": "applied",
          "style": {"border.width": 4},
          "colors": {"kiwishelf.fill_color": "#14201CB3"}}}
```

`style` and `colors` hold every path, shortened here. See
[`look_change`](lua-reference.md#events) for when it stays silent.

### Running a Command per Event

`watch` runs a command once per event:

```sh
kiwidesk watch space_change -- sketchybar --trigger kiwi_space
kiwidesk watch -- sh -c 'echo "$KIWIDESK_EVENT" >> ~/events.log'
```

Event names go before `--`, as with `subscribe` (none means every
event), and a name the app does not know is reported on stderr; the
command and its arguments go after it and run without
a shell, so wrap shell syntax in `sh -c`. Each run gets the event's
JSON line on stdin, and these variables:

- `KIWIDESK_EVENT` — the event name.
- `KIWIDESK_DATA` — the event's `data` object as JSON.
- `KIWIDESK_<KEY>` for each top-level string, number or boolean
  in `data`, upper-cased: `KIWIDESK_SPACE_ID`, `KIWIDESK_WINDOW_ID`.

Runs happen one at a time, in event order; events that arrive
during a run wait for it. A command that exits non-zero is reported
on stderr and the watch continues. The watch reconnects across a
relaunch, as `subscribe --reconnect` does, and runs until stopped.

## Raw IPC Protocol

Anything that can write to a UNIX socket can drive KiwiDesk —
newline-delimited JSON, one request per line:

```sh
printf '{"command":"set_mode","args":["1","grid"]}\n' \
    | nc -U ~/Library/Application\ Support/KiwiDesk/KiwiDesk.sock
```

Response:

```json
{"status": "success"}
{"status": "error", "error": "unknown command: ..."}
```

:::unreleased
Replies come in the order of the requests. A command that takes a
while, such as `export_log`, holds back the replies to later lines on
its own connection only.
:::

Unknown commands come back with a did-you-mean suggestion when
a close match exists.

A request may add `"report_changes": true` — `kiwidesk mcp` does —
and the response then carries a `changes` object: the live
`profile`, and the setting leaves the command changed under
`touched`, each an `id` (a JSON Pointer such as
`/settings/border/width`, `/space_modes/2` or
`/app_wide/refusal/sound`, `/app_rules/com.spotify.client`), an
`owner` (`profile`, `shared_look`, `shared_rules`, `app_wide`,
`init_lua` or `none`), its live `value`, whether that is the
`stored` one, and a `not_keepable` reason where no keep can write
it. Ids sent as `"keep_watch": [...]` come back judged the same way
under `watched`. `keep_settings` writes those ids as they are live
and answers which ones it `kept`, which it could not
(`not_keepable`), the live `profile`, the profiles wearing a kept
shared look (`followers`) and the profiles whose rule a kept rule
changed (`rule_profiles`). A value set for every profile without its own is named under `/shared`, such as `/shared/focus_wrap`, and is kept
there with no profile loaded too. An `/app_wide` value is kept in
`gui.json`, with no profile loaded too:

```sh
kiwidesk keep_settings /settings/border/width
```

:::unreleased
The fallback Space and a lineup are named under `/arrangement` and kept
in the profile. A Space's pin and the screens' numbers are named there
too, but only `save_profile` stores them, with everything else that is
live (`saved_with_profile`).
:::

A touched leaf whose value has no effect, or plays as another, on
some screen or in some layout carries an `effect`: a `reason` and,
where it plays as another value, `plays_as`. The first set covers
the bars' and the Pocket's visibility set without a screen, and
the reveal style:
`beside_always_bar` (an `auto` bar shares its edge with an `always`
one, so it stays shown), `bar_on_pocket_edge` (an `auto` Pocket sits
on the edge of a bar shown at rest), `no_plate` (`grow` on a `boxed`
background plays as `unfold`) and `no_bar_hides` (no bar ever hides,
so the reveal style does nothing). A write that changes nothing
touches no leaf, so it carries no `effect`. The CLI asks for the
report on every command and prints one line per `effect` to
stderr; `kiwidesk mcp` appends the same line to its answer. With a
`boxed` background and a bar that hides, it prints this one line
(wrapped here):

```sh
kiwidesk kiwishelf.set_reveal_style grow
# note: /settings/kiwishelf/reveal_style: grow plays as unfold: \
#   a boxed background draws no plate to grow from.
```

`revert_settings` is its twin: it puts those ids back to the value
the live profile or its shared look stores, applied live, and
answers which ones it `reverted` and which it could not
(`not_revertable`, each an `id` with its `reason`: `not_a_setting`,
`not_keepable` or `not_applied`). It takes settings leaves only; a Space's
layout and the rules are left as they are live.
