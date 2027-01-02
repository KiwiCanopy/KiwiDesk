---
title: Lua Reference
description: The complete init.lua / config API — every setting
  in expects → does → example form.
tableOfContents: { maxHeadingLevel: 2 }
---

# Lua Reference

KiwiDesk is configured through a single Lua file:

```
~/.config/KiwiDesk/init.lua
```

It is created with a commented starter template on first launch
and re-read on `kiwidesk reload_config`. The embedded
interpreter is **Lua 5.5** with the full standard library.

**Start here:**

- [Keybindings](#keybindings): run an action from a key.
- [Navigation & Movement](#navigation--movement): the actions you
  bind most.
- [Layouts & Gaps](#layouts--gaps): a layout and gaps per Space.
- [Window Rules](#window-rules): where an app's windows open,
  and which never tile.
- [Events](#events) and [External Commands](#external-commands):
  react to KiwiDesk and run programs.
- [Startup Scripts](#startup-scripts): what runs when the file loads.
- [What coexists with the Settings
  app](#what-coexists-with-the-settings-app-and-what-doesnt): read
  it before the first `bind`.

Three safety rails apply to all Lua code:

- Any single call into the VM is aborted after **500 ms**, so an
  accidental `while true do end` cannot freeze KiwiDesk. A call
  blocked outside Lua, such as a pipe read or a hung network
  volume, is not stopped: KiwiDesk waits until it returns
  ([Accepted limitations](accepted-limitations.md)).
- A callback (event handler or keybinding) that errors or
  times out is **disabled** and logged; everything else keeps
  working until the next `reload_config`.
- A typo'd function name on `KiwiDesk` or a layout table
  (`scroll.set_width(…)` for `scroll.set_slot_size(…)`) does
  **not** abort the config: the call becomes a no-op that logs
  a did-you-mean hint, and everything below it still runs.
  During a config load the typo is also reported in the menu
  bar's **Config Issues** window.

A refused call returns `nil` plus the refusal's message, Lua's own
`fail` idiom, and still logs it. A success returns what its entry
below says. This holds for every function KiwiDesk adds to Lua,
`bind`, `on` and `exec` included:

```lua
local ok, err = KiwiDesk.set_gap_global("wide")
if ok == nil and err then print(err) end
```

A check like `if r` or `r == nil` works as before. A call with no
reply returns nothing on success, so test the message to tell a
refusal from it. A misspelled or retired name returns nothing; its
hint goes to the log and Config Issues, as above.

:::unreleased
A refused query — a `get_*`, `list_*`, `current_*` or `explain_*`
call, `help` or `version` — is not logged: only the script that
asked gets its message. A refused
command run from the menu bar, Settings or the CLI is logged the
same way as one from Lua.
:::

## Settings app vs init.lua

The Settings app stores its settings in
`~/.config/KiwiDesk/gui.json` plus profile JSON files.
**Saving never rewrites `init.lua`**: the file is yours, for
event hooks and custom Lua. For the GUI workflow, see the
[user guide](user-guide.md).

A migrated file's previous version is kept in
`~/Library/Application Support/KiwiDesk/migration-backups/` — see
the [user guide](user-guide.md#older-versions-and-migration-copies).

### profile or shared

:::unreleased
These commands set a value a profile may keep for itself, while every
other profile follows the shared one:
[`set_mode_cycle`](#set_mode_cycle),
[`set_space_history`](#set_space_history),
[`set_focus_wrap`](#set_focus_wrap),
[`set_float_automatically`](#set_float_automatically),
[`gesture.bind`](#gesturebind), [`gesture.unbind`](#gestureunbind),
[`gesture.restore_defaults`](#gesturerestore_defaults),
[`scroll_gesture.set_natural_scrolling`](#scroll_gestureset_natural_scrolling),
[`scroll_gesture.set_long_swipes`](#scroll_gestureset_long_swipes),
[`tiling.set_off_hides_borders`](#tilingset_off_hides_borders) and
[`tiling.set_off_hides_bars`](#tilingset_off_hides_bars). Each takes
one of two words as its last argument:

- `"profile"`, the default: the loaded profile gets its own value.
  The shared one, and every other profile, stay as they are.
- `"shared"`: the value every profile without its own uses. If the
  loaded profile keeps its own, nothing changes now; the answer's
  `in_effect` is `false` and the CLI says so.

While `init.lua` loads, and when no profile is loaded, the default is
`"shared"` and `"profile"` fails. A `KiwiDesk.exec` started from
`init.lua` may call back after the load, where the default is
`"profile"`.

Neither writes a file. The value lasts until the files are applied
again: a profile switch, a screen change, a config load, a saved
shortcut or rule, or a deleted Space that had shortcuts.
`kiwidesk keep_settings` stores each value where the command set it:
the loaded profile's own in that profile, a `"shared"` one for every
profile without its own. `save_profile` stores the two tiling values
alone.

```lua
KiwiDesk.set_focus_wrap("off")            -- the loaded profile
KiwiDesk.set_focus_wrap("off", "shared")  -- every profile without its own
```

The answer carries `reach` (`"profile"` or `"shared"`), `profile` (the
loaded profile's name, or `null`) and `in_effect`, which is left out
while `init.lua` loads.
:::

### What coexists with the Settings app, and what doesn't

Whether the Settings app or `init.lua` owns your configuration
depends on **what your `init.lua` declares**, not on whether the
file exists.

**Coexists — stays GUI-managed.** Code that declares no rule
table and no binding runs alongside `gui.json`:

```lua
-- Event hooks, control flow, helpers, print, locals — all fine.
for _, event in ipairs({ "space_change", "focus_change" }) do
  KiwiDesk.on(event, function()
    KiwiDesk.exec("sketchybar --trigger kiwidesk_update")
  end)
end
```

**Makes `init.lua` the owner — Lua-managed.** Declaring any of
these hands ownership to the file: the Settings app shows a raw
Lua editor and offers **Adopt into Visual Editor…**, and a fresh
desk gets no `gui.json` seeded over it:

- Window-rule tables — `app_rules`, `float_rules`, `tile_rules`,
  `ignore_rules`.
- Keybindings — `KiwiDesk.bind`, `KiwiDesk.define_layer`,
  `KiwiDesk.bind_profile_to_desktop`.

`titled_app_rules` counts as a window-rule table too.

`KiwiDesk.define_sequence` counts as a keybinding too, and so does a
[`gesture.bind`](#gesturebind) or [`gesture.unbind`](#gestureunbind)
call.

```lua
-- Any one of these makes init.lua the config owner:
float_rules = { "com.apple.systempreferences" }
KiwiDesk.bind("hyper+h", function() KiwiDesk.focus("left") end)
```

**Stops the first-launch seed — a setting.** A setting leaves the
owner as it is once `gui.json` exists. On a desk with no
`gui.json` yet, declaring one keeps KiwiDesk from seeding the
default, and the configuration is `init.lua`'s until `gui.json` exists. A
setting is:

- Any `set_*` verb on `KiwiDesk` or on a namespace table —
  `KiwiDesk.set_mode`, `bsp.set_ratio_h`,
  [`kiwishelf.set_thickness`](#kiwishelfset_thickness),
  [`kiwihub.set_key`](#kiwihubset_key), … — plus
  `border.fit_gaps`.

:::unreleased
The `clipboard.set_*` verbs are the exception: they are this Mac's own
and leave the seed and the owner as they are.
:::

[The user guide](user-guide.md#how-the-app-and-initlua-coexist)
says how a setting in `init.lua` behaves beside a `gui.json`.
To keep the GUI in charge, put settings and rules in the Settings
app, or **Adopt** an existing file.

At a config load, when the live profile or `gui.json` replaces a
value `init.lua` set, Config Issues lists it: one row per setting,
with the file whose value won. A setting is named by its JSON key
(`kiwishelf.dim_factor`, `refusal.sound`), a rule by its family and
key (`app_rules[com.apple.mail]`). A profile applied later — a
Desktop binding, a screen change — adds no row. What it cannot see
is in [Accepted limitations](accepted-limitations.md).

## Navigation & Movement

The verbs you bind to shortcuts to move focus and windows
around. Direction arguments are `"left"`, `"right"`, `"up"`,
or `"down"`.

### focus

**Expects:** a direction (`"left"`, `"right"`, `"up"`, or
`"down"`).

**Does:** moves keyboard focus to the neighboring window in
that direction, following the active layout's geometry. In
monocle and scrolling layouts, directions on the layout's
orientation axis follow the window order instead: monocle
cycles and scrolling steps to the previous/next window.
Cross-axis directions keep the geometric search. The track
layout steps in window order along its axis, within the
focused track, and across it to the neighboring track.

Across tracks, focus lands on the window nearest by centre. Where
the focused window faces several windows on its screen alike —
it spans more than one of them, or two lie equally near — focus
returns to the window it came from when that is one of them,
and otherwise takes the first of them in window order. A hop
onto another screen keeps only the return; floating windows keep
the nearest by position.

:::unreleased
In a Scrolling row whose columns hold several windows, the scroll
direction steps column to column, to the shown window nearest by
centre, and the other direction steps through the windows of the column.
Past the column's end that way, only floating windows are searched before
`set_focus_wrap` applies.
:::

What happens past the last window that way is
[`set_focus_wrap`](#set_focus_wrap)'s.

The search is two-tier: **tiled windows always win**, and only
when no tiled window lies in the pressed direction are the
space's *floating* windows (including floating sticky windows
shown on the space) considered, by their live frames. Transient
panels (Spotlight-style launchers) and fullscreen windows are
never focus targets. A float parked
*exactly* on a tiled slot is reached by no direction — click it
or cycle to it instead
([Accepted limitations](accepted-limitations.md)). `swap` is
tiled-only.

A float past the last window that way is reached before focus
wraps or leaves the screen, except under `"this_screen"` in
Scrolling, Monocle and Track, where the wrap wins: there a float
past that edge is reachable on the cross axis only, except with a
single tiled window, when it is reachable on both axes.

While a KiwiVision lens is on with
[`keep_focus`](#kiwivisiondefine_lens), `focus` and `swap` skip
the windows the lens leaves out.

**Example:**

```lua
KiwiDesk.focus("left")
```

### focus_window

**Expects:** a window id, as `list_windows` and `get_state` report
it.

**Does:** focuses that window. One on another Space switches to
that Space, landing on it, as clicking it in the Space Bar does. A
window in native full screen, on a Desktop no screen shows, or
unknown to KiwiDesk is refused.

**Example:**

```lua
KiwiDesk.focus_window(1234)
```

### focus_app_window

**Expects:** a direction, `"next"` or `"prev"`.

**Does:** focuses the focused app's next or previous window,
wherever it is: another Space, another screen, or a macOS Desktop
no screen shows. The order is the one a repeat press of
[`focus_or_spawn`](#focus_or_spawn) walks — Spaces in the order
the Space Bar lists them, then each window's slot, wrapping around
— and `"prev"` walks it backwards. Minimized windows are skipped
and stay minimized. A window on a Desktop no screen shows is
reached by switching, as [`focus_desktop`](#focus_desktop) does. It
is refused with no other window of the app, with another app in
front, or when the Desktop holding the next window cannot be
switched to. It has no shortcut until you bind one.

macOS has its own **Move focus to next window** (System Settings ▸
Keyboard ▸ Keyboard Shortcuts… ▸ Keyboard), whose key depends on
your keyboard layout. It cycles the front app's windows on the
current Space only, most recently used first. `focus_app_window`
also reaches the app's windows on other Spaces and on Desktops no
screen shows, in a fixed order.

**Example:**

```lua
KiwiDesk.bind("alt+tab", function()
    KiwiDesk.focus_app_window("next")
end)
KiwiDesk.bind("alt+shift+tab", function()
    KiwiDesk.focus_app_window("prev")
end)
```

### focus_space_window

**Expects:** a direction, `"next"` or `"prev"`.

**Does:** focuses the next or previous window of the Space you
are on: along the row on Scrolling and Monocle, as the focus keys
step there, and elsewhere in the Space's own order, floating
windows included and one in native full screen skipped, wrapping
at the ends. It skips a window a KiwiVision lens leaves out. It is
refused with no focused window or no other window to reach. It
is the `walk` gesture family's one step
([Gesture actions](#gesture-actions)).

:::unreleased
In a Scrolling Space whose columns hold several windows it goes through
every window in the Space's own order, each window of a column in turn,
and wraps at the ends.
:::

**Example:**

```lua
gesture.bind("wheel", "control+option", {
  up = "KiwiDesk.focus_space_window(\"next\")",
  down = "KiwiDesk.focus_space_window(\"prev\")",
})
```

### swap

**Expects:** a direction (`"left"`, `"right"`, `"up"`, or
`"down"`).

**Does:** swaps the focused window with its neighbor in that
direction; the two trade slots in the layout. The neighbor is
found the way `focus` finds it, including the window-order
stepping on a monocle or scrolling orientation axis and in
track spaces, where a cross-axis swap trades the two windows
between their tracks and the track boundaries stay put.

At the last window that way, `swap` follows
[`set_focus_wrap`](#set_focus_wrap), going round to where `focus`
would land; under `off` it stops. Under `this_screen` a row goes
round like a deck of cards: in Scrolling, Monocle and along a
Track's track, the window moves to the far end and the rest close
up, so `A B C D` swapped right from D gives `D A B C`. A Track
window alone in its track takes the whole track to the far end of
the track order. In BSP, Stack and Grid, and from a Track window
sharing its track, the window trades places with the one focus
lands on. Under `all_screens` a row's window moves over to the
next screen and nothing comes back: from Scrolling, Monocle or
along a Track's track it enters the Space that screen shows, an
empty one too. A Scrolling or Monocle row there that runs the
way you pressed takes it at the end nearest the press; anywhere
else it lands where [`move_to_space`](#move_to_space) would put
it. A screen showing a full-screen Space refuses it. Across a
row, across a Track's tracks, in BSP, Stack and Grid, and for a
sticky window, it trades instead with the window that focus
lands on in the next screen, passing over a screen whose Space
holds only floating windows. Focus follows the window, and a
floating window stops at the edge. A swap that names its
window moves no focus.

:::unreleased
In a Scrolling row whose columns hold several windows, a swap along the
row trades the two windows between their columns, and a swap across it
trades two windows of the column. [`track.swap`](#trackswap) trades
whole columns. Under `this_screen`, a swap along the row takes a window
alone in its column round to the row's far end, and one that shares its
column trades places; a swap across the row goes round inside the column,
the others closing up.
:::

Where several windows tie, `swap` takes the first of them in
window order and never the window focus came from.

**Example:**

```lua
KiwiDesk.swap("right")
```

A window id in place of the direction, as
[`list_windows`](#list_windows) reports it, swaps the focused
window with that window, and focus goes with your window wherever
it lands — onto another screen, or into a Space no screen shows,
which `swap` then switches to. A second id swaps the two named
windows, neither of which needs the focus; focus stays where it
is unless one of them lands in the Space you are on, which then
focuses it. Two windows in different Spaces, on one screen or
two, trade places: each takes the other's slot. A window in
native full screen and a sticky window that cannot change Space
are refused.

A floating window trades with a tiled one: it takes the tiled
window's slot and tiles, and the tiled window floats at the
floating window's frame, on its screen, whatever
[`set_float_placement`](#set_float_placement) says, and stays
floating when it reopens. A floating window
[`make_tiled`](#make_tiled) would refuse to tile, and two floating
windows, are refused. A direction swap never trades with a
floating window.

A window swapped with itself, a pocketed window and those
refusals say why in a cue on the window.

A direction followed by a window
id swaps that window with its neighbour in that direction, in the
Space you are on, and moves no focus.

```lua
KiwiDesk.swap(1234)
KiwiDesk.swap(1234, 5678)
KiwiDesk.swap("left", 1234)
```

### swap_here

**Expects:** a window id, as [`list_windows`](#list_windows)
reports it.

**Does:** brings that window into the focused window's slot and
focuses it; you stay where you are, and the focused window takes
the other window's place, in its Space or on its screen. Refused
as for [`swap`](#swap).

**Example:**

```lua
KiwiDesk.swap_here(1234)
```

### focus_space

**Expects:** a space identifier (number or string).

**Does:** switches to that space, hiding the current space's
tiled windows and revealing the target's. Keyboard focus
follows: the target's focused window (or its first window when
none is stamped) is raised and its app activated; on an
**empty** space Finder, which owns the desktop, becomes the app in
front. If macOS drops the activation, the post-switch settle
(~300 ms) detects the unchanged frontmost app and re-raises once.

On an empty space the desktop itself takes the keyboard, not a
Finder window ([limits](accepted-limitations.md)).

When the target Space is on another screen, the pointer moves
there too, whether or not
[*mouse follows focus*](#mouseset_follows_focus) is on: onto the
focused window, or to the centre of that screen's usable area
when the Space is empty. It stays put when it is already on that
screen or a mouse button is held. A move-and-follow onto another screen's Space
does the same.

**Example:**

```lua
KiwiDesk.focus_space(2)
KiwiDesk.focus_space("mail")
```

### focus_spaces

**Expects:** a table of space identifiers, each laying out in an
area of its own, and optionally the one of them to focus. An
unsplit screen is one area; a screen
[split into areas](#set_display_areas) has one per part. The CLI
form is [cli.md](cli.md)'s.

**Does:** shows every listed space in its area in one switch: one
layout pass, one `space_change` event naming the focused space,
and one visit on each trail of the
[Space history](#set_space_history), so across all screens only
the focused space counts. The focus goes to the named space, else
stays in its area: the listed space there takes it, and with none
listed there the focus stays where it is. Only the focused
space's area plays the [Space transition](#set_space_transition).

A call that leaves the focused Space and every Space on screen as
they were sends no [`space_change`](#events) event.

It refuses a list naming an unknown space, two spaces in one
area, a space on no connected screen, or a focus it does not
list, and switches nothing.

**Example:**

```lua
KiwiDesk.focus_spaces({ 1, 5 })
KiwiDesk.focus_spaces({ "mail", "chat" }, "chat")
-- Space 5 in its area; the focus stays where it is
KiwiDesk.focus_spaces({ 5 })
```

### define_lineup / delete_lineup

**Expects:** `define_lineup` takes a name, a table of cells and
optionally an options table; `delete_lineup` takes a name.

**Does:** a **lineup** is a named choice of one Space for each
area it names, under one screen count. `define_lineup` adds one
for this session, or replaces the one of its name; a name is
case-sensitive and names one lineup. Each cell's key is the area's
full slot, `"C/N"` for Screen N of C screens, or `"C/N#id"` for
one of its areas, as [list_monitors](#list_monitors)' `areas[].slot`
prints it; its value is a Space. The options are `icon`, an SF
Symbol name, and `focus`, the key of the cell whose area takes the
focus when
[`focus_lineup`](#focus_lineup--focus_lineup_next--focus_lineup_previous--focus_lineup_last)
shows the lineup.

It refuses an empty name, cells at two screen counts, a Space in
two cells, a key that is no slot, a value that is no Space, an
empty table, an options value that is no table, an unknown option,
an `icon` that is no name and a `focus` that is none of its cells.
`delete_lineup` refuses a name no lineup has.

A count the profile has no screen setup for yet is accepted, since
`init.lua` runs before KiwiDesk knows the screens and a screen
setup with that count can arrive later. [get_state](#get_state)
marks such a lineup with `known_count` false, and
[list_monitors](#list_monitors)' `areas[].slot` shows the counts
and slots of the screens connected now.

Like the other declarations, a lineup lasts the session: each
load of `init.lua` declares it again, and a lineup a profile
stores comes back at the next load after a `delete_lineup`.
[get_state](#get_state) lists every lineup, which of its cells
still match where their Spaces lay out, and the one shown.

:::unreleased
[`keep_settings`](cli.md#raw-ipc-protocol) stores such a lineup, or its
deletion, in the loaded profile.
:::

**Example:**

```lua
KiwiDesk.define_lineup("Work", { ["2/1"] = "mail", ["2/2#1"] = 4 },
    { icon = "briefcase", focus = "2/2#1" })
KiwiDesk.delete_lineup("Work")
```

### new_space

:::unreleased
**Expects:** nothing.

**Does:** makes a [temporary Space](spaces-and-desktops.md) next to the
current one, in the same area, and goes there. It is called `T1`, `T2`
and on, by the lowest free name. **New Space** on a Space's right-click
menu makes one next to that Space and stays where you are.

It returns a table with the new Space's name as `space`. It refuses
while `init.lua` loads. With no profile live, as under a config
`init.lua` owns, the Space is an ordinary one and stays until you
delete it.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+n", function() KiwiDesk.new_space() end)
```
:::

### focus_space_temporary

:::unreleased
**Expects:** nothing.

**Does:** goes through the
[temporary Spaces](spaces-and-desktops.md) of all screens. From any
other Space it goes to the temporary one you used last. From a
temporary one it goes to the next in the list, and from the last to the
first: the order of the list counts, not the number in a name. With
none there it makes one, as [`new_space`](#new_space) does. The Space
KiwiDesk made for a screen that had none is left out.

It returns a table with the Space's name as `space`. It refuses on the
only temporary Space, while `init.lua` loads, and with no profile live,
where no Space is temporary.

It is **Go to temporary Space** under Settings ▸ Shortcuts, on `⌃⌥0`
where that is free.

**Example:**

```lua
KiwiDesk.focus_space_temporary()
```
:::

### new_lineup

:::unreleased
**Expects:** nothing.

**Does:** makes one new Space in each area — a screen that is not
split is one area — and shows them all in one switch. The focus stays
in the area it is in. The Spaces are called `T1`, `T2` and on, by
the lowest free names, each stands next to the Space its area showed,
and they are [temporary](spaces-and-desktops.md). Together they are a temporary
lineup, `Temp`, then `Temp 2`, in your language. Every lineup command
works on it by that name.

The lineup loses a Space when that Space goes, and goes with the last
one. It lasts through a reload, a Settings Save and a restart, and no
save writes it into the profile. A Space you move to another area, or
whose screen gets another number, takes its place in the lineup along.
`delete_lineup` removes the lineup and leaves its Spaces. When a profile
or `define_lineup` brings a lineup of the same name, the temporary one
takes the next free name.

It returns a table with the lineup's `name` and `cells`, each slot
mapped to its Space. It refuses where there is only one area, where
the only screens are identical ones KiwiDesk cannot tell apart, where
neither a profile nor a built-in Standard is live, and while `init.lua`
loads. **New Lineup** on a Space's right-click menu does the same.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+shift+n", function() KiwiDesk.new_lineup() end)
```
:::

### focus_lineup / focus_lineup_next / focus_lineup_previous / focus_lineup_last

**Expects:** `focus_lineup` takes a lineup's name; the other three
take nothing.

**Does:** `focus_lineup` shows the lineup: each cell's Space in
its area, in one switch, as [focus_spaces](#focus_spaces) does —
one layout pass, one `space_change` event, or none where the
[Spaces shown stay as they were](#events), and one visit on each
trail of the [Space history](#set_space_history). An area the
lineup names no cell for keeps what it shows, and a cell whose
Space no longer lays out in its area does nothing. The focus goes
to the lineup's `focus` cell, and on another screen the pointer
moves there too, as [focus_space](#focus_space) does. With no
`focus`, or while that cell does nothing, it stays in its area: the
lineup's Space there takes it, and where the lineup names none there
the focus stays where it is. Afterwards each area still switches on
its own. To pick the focus for one call, use [focus_spaces](#focus_spaces).

`focus_lineup_next` and `focus_lineup_previous` show the next or
previous lineup in definition order, from the one shown now, or
else from the lineup last left. They skip a lineup for another
screen count and one with no cell that can show, and wrap round
the list unless [`set_focus_wrap`](#set_focus_wrap) is `off`.

`focus_lineup_last` shows the lineup you left last: from a lineup
shown whole, the one shown before it; after you changed one of
its areas by hand, the lineup that change broke. Repeated, it
toggles between two. [focus_space_last](#focus_space_last)
reads only the Space history and this only the lineup one.

The lineup shown now is the one whose every live cell shows;
where several are, the one a lineup verb showed last, else the
first in definition order. [get_state](#get_state) names it
`current_lineup`, and the [`lineup_change`](#events) event fires
when it changes.

Each refuses, switching nothing, where there is no such lineup,
the lineup is for another screen count, or none of its cells can
show. `focus_lineup_next` and `focus_lineup_previous` refuse where
no other lineup can show, or at the end of the list while
`focus_wrap` is `off`; `focus_lineup_last` refuses where no lineup
has been left yet. Those three bump the focused window's ring as a
Space step at its end does.

**Example:**

```lua
KiwiDesk.focus_lineup("Work")
KiwiDesk.focus_lineup_next()
KiwiDesk.focus_lineup_last()
```

### focus_space_or_lineup_last

**Expects:** nothing.

**Does:** reverts the last switch, whether that was a Space or a
lineup. The revert is a switch too, so the next press goes forward
again.

Every area the switch changed gets the Space back that it showed
before, in one pass, and the focus returns to where it was. So a
lineup you broke by changing one area comes back whole, and a
lineup shown over other Spaces gives them all back.

It goes by what was on screen, not by the focused area or the
[Space history](#set_space_history): moving the focus to a Space
already shown is no switch. A macOS Desktop switch, a screen
connected or unplugged, or a profile that loads does not replace the
last switch either. [focus_space_last](#focus_space_last) is the verb
for the history. A Space that is gone, or now sits in another area,
does not come back; where that is the Space that had the focus, the
focus stays in its area. With nothing to go back to it refuses, and
the focused window's ring bumps.

**Example:**

```lua
KiwiDesk.focus_space_or_lineup_last()
```

### focus_space_previous / focus_space_next

**Expects:** nothing.

**Does:** switches the focused window's screen to the previous or
next Space in that screen's order — the Space Bar's, an empty
Space included where the bar hides it. It never creates a Space.
The ⌃⌥⌘ + scroll gesture takes the same step on the screen under
the pointer.

By default the [scroll Space step](#scroll-focus-and-space-step)
takes it: a swipe with ⌃⌥⌘, a mouse's sideways wheel with ⌃⌥.

Past the last Space it wraps to the first, and past the first to
the last, on the same screen — never onto another one. With
[Wrap around](#set_focus_wrap) `off` it stops there instead: the
focused window's ring bumps toward the step, as at the end of a
row, and nothing switches. A screen with one Space stops there
too. A wrap slides in the key's direction.

On a screen [split into areas](#set_display_areas) each area has
its own Space order: the key steps the area the focused window is
in, the gesture the area under the pointer, and a wrap stays in
that area.

Seeded on `⌃⌥⌘←` and `⌃⌥⌘→` for a new setup; an existing one
gets them through **Default shortcuts ▸ Restore…**.

**Example:**

```lua
KiwiDesk.focus_space_next()
```

### focus_space_back / focus_space_forward

**Expects:** nothing.

**Does:** goes back to the Space you were on before this one, and
forward again — a browser's back and forward over the Spaces you
visited, never over the Space order. Every arrival counts as a
visit: a key, a Space Bar click, a move-and-follow, a macOS
Desktop switch that brings a bound profile's Space. Back and
forward only move along what you visited; visiting a Space any
other way clears the forward half.

[`set_space_history`](#set_space_history) says whose visits they
walk: each screen's own (the default, acting on the focused
window's screen) or one history across every screen. A visit to a
Space that has since gone is skipped, and a held Space renumbered
on a screen change keeps its visits. At the end of the history
the focused window's ring bumps and nothing switches. The history
starts fresh each time KiwiDesk starts.

Seeded on `⌥⌘Tab` (back) and `⌥⌘⇧Tab` (forward) for a new setup;
an existing one gets them through **Default shortcuts ▸
Restore…**.

**Example:**

```lua
KiwiDesk.focus_space_back()
```

### focus_space_last

**Expects:** nothing.

**Does:** toggles between your last two Spaces, like ⌘Tab for
Spaces: it goes to the Space you were on before this one, and used
again it goes back. It reads the same history as
[`focus_space_back`](#focus_space_back--focus_space_forward), and
its arrival is an ordinary visit, so it clears the forward half.
After a back, it returns to the Space the back left. Where that
Space has gone, or per screen now lives on another screen, it goes
to the nearest Space back instead; with nothing to go to, the
focused window's ring bumps.

It is **Go to last Space** under Settings ▸ Shortcuts, with no key
by default; the trackpad's three-finger tap runs it
([trackpad gestures](#gestures)).

**Example:**

```lua
KiwiDesk.focus_space_last()
```

### focus_display_last / focus_display

**Expects:** nothing for `focus_display_last`; a direction
(`"left"`, `"right"`, `"up"` or `"down"`) for `focus_display`.

**Does:** moves focus to another screen, switching to the Space
that screen shows — its last focused window comes forward and
the pointer follows. Neither changes which Space a screen shows;
an empty one still becomes the focused screen, so the next press
acts from it.

- `focus_display_last` goes to the screen you were on before, like
  ⌘Tab for screens: with two screens one key toggles between them,
  with three or more it returns to the one you were on just before.
  Every arrival on a screen counts — a key, a click, hover focus,
  a focus key past the last window, a move-and-follow, a Space Bar
  click. The record starts fresh each time
  KiwiDesk starts; with two screens and nothing recorded it goes to
  the other one.
- `focus_display` goes to the nearest screen in that direction, by
  the arrangement in System Settings ▸ Displays. A screen counts
  only where it overlaps the focused screen across that direction,
  so a diagonal one is no neighbour, and focus stops at the edge.

With one screen, or with nothing recorded among three or more, the
focused window's ring bumps and the command fails with `no other screen`;
`focus_display` at an edge bumps toward it and fails with
`no screen <direction> of focus`. Each visit also counts in the
[Space history](#focus_space_back--focus_space_forward).

On a screen [split into areas](#set_display_areas) each area
counts as a screen here: `focus_display_last` returns to the area
you were last in, and `focus_display` reaches the nearest area in
that direction.

`focus_display_last` is **Go to last screen** under Settings ▸
Shortcuts ▸ Built-in ▸ Focus, with no default chord; `focus_display` is
Lua and CLI only.

**Example:**

```lua
KiwiDesk.focus_display_last()
KiwiDesk.focus_display("right")
```

### move_to_display_last / move_to_display

**Expects:** nothing for `move_to_display_last`; a direction
(`"left"`, `"right"`, `"up"` or `"down"`) for `move_to_display`.

**Does:** moves the focused window into the Space another screen
shows, an empty one included, by the rules of
[`move_to_space`](#move_to_space). The screen is the one
[`focus_display_last` / `focus_display`](#focus_display_last--focus_display)
would go to.

You stay where you are, so pressing again sends the next window
to the same screen.

Where no screen answers, the focused window's ring bumps, nothing
moves, and the command fails with `no other screen` or
`no screen <direction> of focus`. A screen showing a full-screen
app takes no window: a pill on the window says so, and the command
fails with `a window cannot move to a screen showing a full-screen
Space`.

`move_to_display_last` and its follow form are **Move to last
screen** and **Move to last screen & follow** under Settings ▸
Shortcuts ▸ Built-in ▸ Move windows, with no default chord;
`move_to_display` and its follow form are Lua and CLI only.

**Example:**

```lua
KiwiDesk.move_to_display_last()
KiwiDesk.move_to_display("right")
```

#### move_to_display_last_and_follow / move_to_display_and_follow

**Expects:** the same as the form without `_and_follow`.

**Does:** the same move, and goes with the window. That arrival
counts as a screen visit, so `move_to_display_last_and_follow`
pressed again sends the window back.

**Example:**

```lua
KiwiDesk.move_to_display_last_and_follow()
```

### move_to_space

**Expects:** a space identifier.

**Does:** moves the focused window to that space **without
following** it — you stay on the current space. The moved
window becomes the target space's focused window, so the first
time you switch there it is the window you land on.

A window already in that space stays where it is: the call fails
and a pill on the window says it is already there. The same holds
for `move_to_space_and_follow`.

A window in native full screen stays on its own Space: the call
fails with `a full-screen window cannot change Space`, and a pill
on the window says so. The same holds for
`move_to_space_and_follow`.

A sticky window moves only where [Sticky Windows](#sticky-windows)
allows. The same holds for `move_to_space_and_follow`.

Where it stays, the call fails with `a sticky window keeps its
Space`.

If the target space is shown on **another screen**, a floating
window is re-anchored onto that screen: it keeps its
*proportional* position (a bottom-right float stays
bottom-right), clamped inside the target's usable area. Tiled
windows arrive through the layout; into a **floating-mode
space** every window is re-anchored the same proportional way.

A drop of a window onto a Space item in the Space Bar performs
the same move, re-anchoring a float the same way. Only a drag
that dwells long enough to **spring** the space open, where you
place the window yourself, keeps it where you released it (see
the user guide).

**Example:**

```lua
KiwiDesk.move_to_space("mail")
KiwiDesk.move_to_space(3)
```

### move_to_space_and_follow

**Expects:** a space identifier.

**Does:** moves the focused window to that space **and**
switches you there with it.

**Example:**

```lua
KiwiDesk.move_to_space_and_follow("mail")
KiwiDesk.move_to_space_and_follow(3)
```

`move_to_space` and `move_to_space_and_follow` take an optional
window id from [`get_state`](#get_state) after the space, and
then move that window rather than the focused one:
`KiwiDesk.move_to_space("mail", 4711)`. An id no managed window
carries is refused. A window moved into the current Space takes
focus there; one moved between other Spaces leaves the current
Space's focus where it is.

### focus_space_and_show_lineup

:::unreleased
**Expects:** a space identifier, then optionally a lineup's name. `nil`
or an empty string leaves the lineup out.

**Does:** goes to that space and shows a
[lineup](#define_lineup--delete_lineup) that holds it, all in one switch.
The focus goes to the space, not to the lineup's `focus` cell. No window
moves to another space.

Without a name, it takes the same lineup
[`move_to_space_and_follow_lineup`](#move_to_space_and_follow_lineup)
would.

It has no default shortcut and no row in Settings.

**Refuses** where no lineup fits. A refused call shows nothing.

**Example:**

```lua
KiwiDesk.focus_space_and_show_lineup("mail")
KiwiDesk.focus_space_and_show_lineup("mail", "Work")
```
:::

### move_to_space_and_follow_lineup

:::unreleased
**Expects:** a space identifier, then optionally a lineup's name and
a window id from [`get_state`](#get_state). `nil` or an empty string
leaves the lineup out ahead of an id.

**Does:** moves the focused or named window to that space and shows a
[lineup](#define_lineup--delete_lineup) that holds it, all in one switch. The focus
goes to the window, not to the lineup's `focus` cell.

Without a name, it takes the lineup shown now if that holds the space,
else the one you left most recently that does, else the first in the
list. KiwiDesk forgets which lineups you left when it restarts. Only a
lineup for the connected number of screens counts, and only where the
space is still in its own area.

A window already in the space stays there and the lineup shows. Where
that space is the focused one and that lineup is the one shown, the
call fails as [`move_to_space`](#move_to_space) does for a window
already in its space.

It has no default shortcut; Settings lists its row once you bind it.

**Refuses** where no lineup fits, and wherever
[`move_to_space`](#move_to_space) does. A refused call moves nothing
and shows nothing.

**Example:**

```lua
KiwiDesk.move_to_space_and_follow_lineup("mail")
KiwiDesk.move_to_space_and_follow_lineup("mail", "Work")
KiwiDesk.move_to_space_and_follow_lineup("mail", nil, 4711)
```
:::

### move_to_window

:::unreleased
**Expects:** a window id from [`list_windows`](#list_windows), then
`"before"`, `"after"`, `"join_before"` or `"join_after"`, then optionally
the id of the window to move.

**Does:** puts the focused or named window directly before or after that
window in its space's order. In the same space the windows reorder; from
another space the window moves over, as
[`move_to_space`](#move_to_space) moves it, without following it.

In a Scrolling space it gets a column of its own there; beside a shared
column it stands before or after the whole column. `"join_before"` and
`"join_after"` put it into the other window's column instead, above or
below that window, or left or right of it where the space scrolls up and
down. They are refused in every other layout and where
[`scroll.set_shared_tracks`](#scrollset_shared_tracks) is off.

In a Track space it joins the other window's track, whatever
[`track.set_new_window`](#trackset_new_window) says, even where that
track is full. In Stack, the first windows of the order are the masters,
as many as [`stack.set_master_count`](#stackset_master_count) says, so a
window put before the last master pushes that one into the stack.

A window that already stands there stays, and the call succeeds.

**Refuses** where either window floats or is full screen, where the other
window is in the pocket, in a space without tiling or is the moved window
itself, and where a sticky window would have to change its space or
stands outside its own.

**Example:**

```lua
KiwiDesk.move_to_window(1234, "after")
KiwiDesk.move_to_window(1234, "before", 5678)
KiwiDesk.move_to_window(1234, "join_after")
```
:::

### move_to_window_and_follow

:::unreleased
**Expects:** what [`move_to_window`](#move_to_window) expects.

**Does:** the same, and goes to the moved window: it gets the focus, and
its space is shown where it was not.

**Example:**

```lua
KiwiDesk.move_to_window_and_follow(1234, "after", 5678)
```
:::

### focus_desktop

**Expects:** a macOS Desktop number, counted across every screen
— the same one `bind_profile_to_desktop` keys on ([which
count](spaces-and-desktops.md#how-desktops-are-numbered)).

**Does:** switches to that Desktop — the *macOS* Desktop, not a
KiwiDesk Space — as a swipe would: the screen that Desktop
belongs to switches, and the bound profile, the remembered
Space and the `desktop_change` event all follow as they do for
a swipe.

**Returns** a table with `switched` — `true` when the screen
moved, `false` when that Desktop was already the one it showed,
with a `note` saying so. Either way the command succeeds; read
`switched` to tell the two apart.

Uses macOS's own window-management bridge, looked up at
runtime: present on macOS 26.6.1, and no earlier build has been
checked. It works on stock settings with SIP on.

Where the bridge is absent, or refuses KiwiDesk as on [macOS
27.3](accepted-limitations.md), KiwiDesk presses macOS's own
**Switch to Desktop** shortcut for that number once. macOS plays
its slide, and KiwiDesk draws no Desktop plate. The shortcut may be
off in System Settings: KiwiDesk turns it on for the press and off
again. The command is refused for a Desktop past 16, and for one
whose shortcut has no keys; from a shortcut the reason is logged,
from the CLI it is printed.

**Example:**

```lua
KiwiDesk.focus_desktop(2)
```

### move_to_desktop

**Expects:** a macOS Desktop number, and optionally a space
identifier — the KiwiDesk Space the window should join when it
gets there.

**Does:** moves the focused window to that Desktop **without
following** it. The window leaves KiwiDesk's view: the Desktop
you stayed on re-tiles without it, and the window is reported
gone with `reason: vanished`, the value a Desktop swipe
produces. When that Desktop is next shown the window rejoins
the **KiwiDesk Space it was in**.

That Space is not always the one you arrive on: `focus_desktop`
opens a Desktop on the Space it remembers for it, and when that
Space is empty a focused-window verb refuses by name —
`the active Space 2 is empty; the focused window (Finder) is in
Space 1 — focus_space 1 first` — the window being parked in its
own Space until you focus that Space.

When that Desktop lives on **another screen**, the window
instead joins the KiwiDesk Space that screen is showing when
the window lands there — for a hidden Desktop, the Space shown
at the moment you reveal it
([#1010](https://github.com/KiwiCanopy/KiwiDesk/issues/1010)).

**Given only a Desktop number**, a Desktop on the same screen
leaves the window's Space unchanged, and a **floating** or
**sticky** window keeps its Space on any screen
(`move_to_space` guards a sticky window the same way). Needs macOS's
window-management bridge, and is refused
without it, as on [macOS 27.3](accepted-limitations.md).

:::unreleased
A sticky window with its
[Desktop reach](#stickyset_desktop_reach) on is moved only until your
screen next switches Desktop, when it is carried back onto that
screen's current Desktop; `override_sticky_reach("off")` first if you
mean it to stay.
:::

One case needs no bridge: on macOS 27.3, the only window of an app
still moves. With more, nothing moves and the command answers `Only apps with
one window can move to another Desktop`
([#3943](https://github.com/KiwiCanopy/KiwiDesk/issues/3943)).

**Naming the Space**: `move_to_desktop(3, "mail")` sends the
window to Desktop 3 and files it into the `mail` Space, created
if it does not exist. When Desktop 3 is hidden, the window
rejoins `mail` when that Desktop is next shown; `mail` need not
be the Space that screen is showing, so the window may sit
parked until you switch to it. When Desktop 3 is already on
screen, the window joins `mail` at once, as
`move_to_space("mail")` would. A **floating** window is filed
too, and on a Desktop already on screen it is re-anchored onto
that screen the way `move_to_space` re-anchors one. A Space
**assigned to another screen** than that Desktop's is refused
([#1150](https://github.com/KiwiCanopy/KiwiDesk/issues/1150)).
A Space on **no screen yet** can be named only while one screen
is connected; with more, name a Space that lays out on that
Desktop's screen, or `pin_space_to_display` one there first. A
**sticky** window takes the guard `move_to_space` does: a
window sticky *everywhere* refuses any Space, and one sticky
*to a screen* refuses a Space on that screen while a Space on
another screen re-homes it
([#445](https://github.com/KiwiCanopy/KiwiDesk/issues/445));
where it refuses, the whole command is refused and the window
does not change Desktop. The second argument is Lua's and the
CLI's; the Shortcuts page's Desktop rows bind the
one-argument form.

**Example:**

```lua
KiwiDesk.move_to_desktop(3)
KiwiDesk.move_to_desktop(3, "mail")
```

Neither `move_to_desktop` nor `move_to_desktop_and_follow` moves a
**full-screen** window, named or focused:
each refuses and the window stays on its Desktop. Either verb can
also [name the window](#move_to_desktop_and_follow).

:::unreleased
A window in the [pocket](#pocket) is refused the same way. One out of
the pocket moves as a window sticky everywhere does, so it takes no
named Space.
:::

With *Displays have separate Spaces* off, naming a Space on another
screen sends the window to that screen and that Desktop in one command.
The command refuses a window it cannot place on the other screen
before it arrives, which can then cross only through the visible
Desktop: a minimized or hidden one, one that has stayed on another
Desktop since KiwiDesk started, and a native tab that became another
window while away.

A window on a hidden Desktop crossing to another screen lands up to
about 150 ms after the command returns. Until it lands, a second
`move_to_desktop` or `move_to_desktop_and_follow` of that window
refuses with `A window moves again once its last move lands.`, so a
script sending one window twice retries after a short wait.

### move_to_desktop_and_follow

**Expects:** a macOS Desktop number, and optionally a space
identifier, as `move_to_desktop` takes.

**Does:** moves the focused window to that Desktop **and**
switches you there with it.

Keyboard focus ends on the window you sent. The pointer moves
only with *mouse follows focus* on.

A follow onto a Desktop on another screen moves the pointer there
too, whether or not *mouse follows focus* is on
([`focus_space`](#focus_space)).

If the target Desktop is **hidden**, focus lands a beat after
the switch, when the window reappears there
([#1007](https://github.com/KiwiCanopy/KiwiDesk/issues/1007)).
If it is already **shown**, focus stays with the window.

With more than one screen, a Desktop its own screen already
shows switches nothing; the window still moves, focus goes with
it, and the return table's `switched` is `false`, describing
the switch alone.

The window is placed as `move_to_desktop` places it, a named
Space included, and the focus you are handed is in that Space.
Needs macOS's window-management bridge, and is refused without it,
as on [macOS 27.3](accepted-limitations.md).

The only window of an app still moves on macOS 27.3, as with
[move_to_desktop](#move_to_desktop).

**Example:**

```lua
KiwiDesk.move_to_desktop_and_follow(3)
KiwiDesk.move_to_desktop_and_follow(3, "mail")
```

`move_to_desktop` and `move_to_desktop_and_follow` take an optional
window id from [`get_state`](#get_state) after the space, and then
move that window rather than the focused one. Pass `nil` for the
space to leave it out: `KiwiDesk.move_to_desktop(3, nil, 4711)`.
`KiwiDesk.move_to_desktop(3, 4711)` names Space 4711, not a window.
An id no managed window carries is refused. A window on a hidden
Desktop, which [`get_state`](#get_state) lists under `away_windows`,
can be named.

A window moved this way changes no focus, except that one filed
into the current Space on a Desktop already on screen takes focus
there. The follow ends with keyboard focus on the window you named,
and shows its Space.

A window on a hidden Desktop joins its Space when it arrives, and
takes focus only if that is the current Space and nothing there holds
it. A sticky one refuses a named Space, and the follow refuses a minimized
or hidden one, since it could not take focus. With *Displays have
separate Spaces* off it can [cross screens](#move_to_desktop) too,
with the limits named there.

### move_space_to_display

**Expects:** a space identifier, then a screen reference — a
**number** (see below) or a **string** matching a connected
screen's fingerprint (as printed by `list_monitors`) or name.

A number names **Screen N**, as `list_monitors` reports it in
`screen`: the live profile's numbering for the connected screens,
with no live profile left to right, ties top to bottom. A renumber saved in
Settings ▸ Screens counts at once, and every connected screen holds
a number. A script that must name one screen whatever the numbering
passes its fingerprint. A number a
held `init.lua` call names before any screen is known —
`pin_space_to_display`, a split, a bar's per-screen value — is
numbered at the first screen report, by the profile live then; on a
setup that profile does not hold, as
[Profile Screen Setups](#profile-screen-setups) numbers it.

**Does:** moves the whole space to that screen **now** and
shows it there (each screen shows one space at a time). A
later screen change (dock/undock), profile load, config reload
or Settings Save puts it back where its pin or automatic
placement says; `pin_space_to_display` makes it stick. Creates the
space if it does not exist. Floating members are re-anchored
onto the new screen, keeping their relative position.

On a screen [split into areas](#set_display_areas) each area
shows one Space at a time, and the screen reference also takes
an area key or an area's name.

**Example:**

```lua
KiwiDesk.move_space_to_display("mail", 2)      -- Screen 2
KiwiDesk.move_space_to_display(3, "DELL U2723QE:3840x2160")
```

### pin_space_to_display

**Expects:** a space identifier, then a screen reference (same
forms as `move_space_to_display`).

**Does:** pins the space to that screen by the screen's
fingerprint, so the assignment survives dock/undock. Creates
the space if new.

A space with no pin follows the main screen.

Under a GUI-managed config the Settings **Canvas** owns pins,
and a pin set from Lua is a session override; under a
Lua-managed config the pin persists across a relaunch.

A screen this pin leaves with no space is seeded one — see
[Profile Screen Setups](#profile-screen-setups).

**Example:**

```lua
KiwiDesk.pin_space_to_display("mail", 2)
```

:::unreleased
### unpin_space

**Expects:** a space identifier.

**Does:** takes the space's pin away, so it follows the main screen
again. A pin to a screen that is not connected goes too, and a space
with no pin stays as it is. Like the pin, this lasts for the session
under a GUI-managed config; `save_profile` stores it.

**Example:**

```lua
KiwiDesk.unpin_space("mail")
```
:::

### set_display_areas

**Expects:** a screen reference (same forms as
`move_space_to_display`), then either nothing, or a direction —
`"side_by_side"` or `"stacked"` — and one size in points per area,
or, from Lua, a list of rects `{x=, y=, w=, h=}` in the screen's
own points, each optionally with an `id` and a `name`.

**Does:** splits one screen into areas, each with its own Spaces,
its own App Bar and Space Bar and its own shown Space; with no
sizes the screen is whole again. The sizes or rects must cover the
screen exactly, with no gap or overlap, every cut running edge to
edge across the part it divides, and no area under 100 points. A
rect list may nest: three areas side by side with the middle one
split top to bottom, or a 2×2 grid. The sizes form splits one way.
The top-left area is area 0: a rect list that gives id 0 to
another area is refused.

The sizes form keeps the screen's previous ids in reading order,
area 0 first, and gives each area past them a new id; with fewer
sizes the last ids go. A rect without an `id` takes 0 when it is
the top-left one and no rect names 0, else a new id. An id is never
given out twice on one screen. The split is stored per profile
under `display_areas`, keyed by screen number; while a profile or
built-in layout is live its split wins (see
[Profiles & Screens](#profiles--screens)). Otherwise a split
`init.lua` makes as it loads lasts while the file makes it. Once
a reload no longer calls `set_display_areas` for that screen, the
screen is whole again.

With a profile or built-in layout live, a split made from the CLI
lasts until a reload or a profile load brings back the stored one;
save the profile to keep it. With neither live, it stays through a
reload. A Save in Settings stores its split.

Once a screen is split, a screen argument —
`move_space_to_display`, `pin_space_to_display`, the bars'
per-screen edge and visibility verbs and a layout's
`set_app_bar_visibility` — also takes an area key, as
`list_monitors` prints it in `areas[].key`, or an area's own name.

`"N#id"` names Screen N's area `id`, as `list_monitors` prints it in
`areas[].numbered_key`.

A split belongs to a screen number, not to a screen: it is stored
under `display_areas` as shares of the screen, and draws on
whichever screen holds Screen N, so a renumber moves it and another
setup of the same count takes it.

A stored split is keyed by `"C/N"`, Screen N at C screens (`"2/1"`
is Screen 1 of two), so a profile keeps a split per screen count.
A number given while `init.lua` loads before any screen is known
waits for the first screen report, as a fingerprint does.

Sizes are read against
the screen they name and kept to 1/1000 of it. A fingerprint names
the number its screen holds now; a number given while no screen is
known yet is stored at once, its sizes read against their own sum.
A screen that is not connected names the number the live profile's
first setup holding it gives it, so its split is the one the
screen holding that number now draws.

A split whose areas would be narrower or shorter than the minimum
window size on the screen it names is refused. A screen that
cannot hold its number's split draws whole; a profile load numbers
its screens so that every split fits where it can, and a
fingerprint then names the number that screen holds in that order.

A number or a screen's name names its first area; what it names
for the bars' verbs is [`space_bar.set_edge`](#space_barset_edge)'s
**Per area**. The screen verbs' directions and last screen reach
areas too ([`focus_display`](#focus_display_last--focus_display)).
A macOS Desktop switch switches all of a screen's areas together.

**Example:**

```lua
KiwiDesk.set_display_areas(1, "side_by_side", 1147, 1146, 1147)
KiwiDesk.set_display_areas(1)                -- whole again
```

### set_display_area_name

**Expects:** an area key, as `list_monitors` prints it in
`areas[].key`, then a name.

**Does:** names that area. Settings and the Space's Screen menu
show the name in place of its position (Left, Middle, Right, Top,
Bottom; on a nested split Middle Top, Top Left and the like; Area 1
onwards once a row or column holds four areas, or an area is split
three levels deep); an empty name goes back to the position. A name made only of digits, or one another
area or screen already has, is refused.

The area may also be named `"N#id"`. A name shaped like `N#id` is
refused too.

**Example:**

```lua
KiwiDesk.set_display_area_name("DELL U3423WE:3440x1440#1", "Calls")
```

### create_space

**Expects:** a space identifier, optionally a layout mode
(`"bsp"`, `"stack"`, `"scrolling"`, `"grid"`, `"monocle"`,
`"track"`, `"floating"`), and optionally a scope: `"session"`
(the default) or `"profile"`. The scope may stand in the mode's
place.

**Does:** creates the space and resolves it onto a screen.
Spaces also appear the first time you reference one
(`focus_space`, `move_to_space`, a keybinding); this verb
creates one, and its mode, up front. If the space already
exists, only the mode is set.

Run from `init.lua`, the space is declared by the script. Run
any other way — a keybinding, the CLI — it is **temporary**: a
switch to another profile holds it while it has windows and drops
it when it has none, it is deleted when its last window leaves,
and Keep and a Settings Save never write it —
only
[`save_profile`](#save_profile-load_profile-delete_profile-set_default_profile)
does. With `"profile"` the space is added to the live profile's
file at once — its place, layout, screen pin and icon — which is
what **Add Space ‹name› to this profile** in Settings ▸ Spaces
does. It is
refused while no profile is live, and for a space `init.lua` or
a built-in layout declares.

Run any way but from `init.lua`, a new space is pinned to the
screen it was made on — the focused window's screen, else the
active one. Run from `init.lua`, it is not pinned, and follows
the main screen.

**Example:**

```lua
KiwiDesk.create_space("scratch", "monocle")
```

### delete_space

**Expects:** a space identifier, and optionally a scope:
`"session"` (the default) or `"profile"`, which also removes
the space from the live profile's file. `"profile"` is refused
while no profile is live, and for a space `init.lua` or a
built-in layout declares.

**Does:** removes the space after moving its windows to the
fallback space (or the first surviving space), and clears the
space from the placement pins and per-space settings. Refuses to
delete the only space. Runtime only: a
space still declared in `init.lua` or the active profile
reappears on the next config load.

**Returns** `nil` for a space nothing declares (and for a refused
delete, which is logged). When the space comes back on the next
config load, it returns a table whose `declared_in` array names
every source that re-creates it: `profile:<name>` (the active
profile — save it to make the removal last), `standard:<name>`
(the built-in layout resolving while no saved profile fits —
save a profile), `init.lua` (a verb there references it — remove
the call). Test the return, not the status (#1509).

A refused delete returns `nil` plus the message.

A screen this leaves with no space is seeded one — see
[Profile Screen Setups](#profile-screen-setups).

**Example:**

```lua
KiwiDesk.delete_space("scratch")
```

> **Renaming a space** has no Lua verb. Rename in the Settings
> app ([Space Identity](#space-identity)), or — with a Lua
> config — change the id in `init.lua` and reload.

:::unreleased
The CLI's [`rename_space`](cli.md#commands) renames one too.
:::

### reset_space_overrides

:::unreleased
**Expects:** a space identifier, and optionally a layout: `"bsp"`,
`"stack"`, `"scrolling"`, `"monocle"`, `"grid"` or `"track"`.

**Does:** drops the layout values the Space sets for itself, that
layout's or every layout's, so it follows the shared ones again. A
size you dragged over one of them goes too. The Space's own gaps,
minimum window size and Maximize values stay. It lasts for the
session; `keep_settings` or `save_profile` stores it.

**Example:**

```lua
KiwiDesk.reset_space_overrides("3", "stack")
```
:::

### move_to_track

**Expects:** `"prev"` or `"next"` (exactly these — no
`previous` alias).

**Does:** in a track-layout space, moves the focused window
into the adjacent track in the sequence, joining it at its end.
The track verbs take **prev/next**, so the same binding keeps
working when the axis flips. On screen:

| Axis | `"prev"` | `"next"` |
|---|---|---|
| `vertical` (columns, default) | the column to the **left** | the column to the **right** |
| `horizontal` (rows) | the row **above** | the row **below** |

`prev` is the lower array index, `next` the higher. Past the
first or last track it opens a **new** track at that edge, as
`own_track` spawning does. Refused when the space is not in
track mode, when `track.set_limit` already caps the tracks, or
when the window already forms the edge track alone. Never
wraps. `focus` and `swap` keep left/right/up/down; only this
verb and [`track.swap`](#trackswap) take prev/next.

:::unreleased
Scrolling spaces accept this verb too. The tracks there are the columns,
or the rows where the space scrolls up and down. A window that shares its
column leaves it first, into a column of its own on that side. A window
alone in its column joins the one that way, as its last window. Refused
for a window alone in the first or last column when moved past that end,
and where [`scroll.set_shared_tracks`](#scrollset_shared_tracks) is off.
:::

**Example:**

```lua
KiwiDesk.move_to_track("next")
```

## Layouts & Gaps

<figure>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 632 879" role="img" aria-label="One flat window list, A to E, drawn by each of the seven layouts at its defaults. Scrolling shows the row running on past the screen edge." font-family="-apple-system, system-ui, sans-serif"><text x="10.0" y="20.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">One Space: one flat, ordered window list. Every layout reads the same list.</text><rect x="10.0" y="30.0" width="38.0" height="24.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="29.0" y="46.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="52.0" y="30.0" width="38.0" height="24.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="71.0" y="46.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="94.0" y="30.0" width="38.0" height="24.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="113.0" y="46.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="136.0" y="30.0" width="38.0" height="24.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="155.0" y="46.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="178.0" y="30.0" width="38.0" height="24.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="197.0" y="46.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><text x="232.0" y="46.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.7">focus on A</text><text x="10.0" y="74.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">Each tiled picture is computed from this list: reorder it and the slots trade windows.</text><text x="10.0" y="104.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">bsp</text><rect x="10.0" y="111.0" width="300.0" height="120.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="10.0" y="247.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">each window splits what the</text><text x="10.0" y="261.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">one before left (alternating, 0.5)</text><rect x="14.0" y="115.0" width="144.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="86.0" y="175.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="162.0" y="115.0" width="144.0" height="54.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="234.0" y="146.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="162.0" y="173.0" width="70.0" height="54.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="197.0" y="204.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="236.0" y="173.0" width="70.0" height="25.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="271.0" y="189.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="236.0" y="202.0" width="70.0" height="25.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="271.0" y="218.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><text x="322.0" y="104.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">stack</text><rect x="322.0" y="111.0" width="300.0" height="120.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="322.0" y="247.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">1 master at 0.6; the stack zone</text><text x="322.0" y="261.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">on the right lines up the rest</text><rect x="326.0" y="115.0" width="173.6" height="112.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="412.8" y="175.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="503.6" y="115.0" width="114.4" height="25.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="560.8" y="131.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="503.6" y="144.0" width="114.4" height="25.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="560.8" y="160.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="503.6" y="173.0" width="114.4" height="25.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="560.8" y="189.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="503.6" y="202.0" width="114.4" height="25.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="560.8" y="218.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><text x="10.0" y="304.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">monocle</text><rect x="10.0" y="311.0" width="300.0" height="120.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="10.0" y="447.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">every window takes the whole</text><text x="10.0" y="461.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">area; the rest wait behind it, or</text><text x="10.0" y="475.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">park in a corner (hide style)</text><rect x="14.0" y="315.0" width="292.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="160.0" y="375.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><text x="160.0" y="391.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.85">B C D E behind, same frame</text><text x="322.0" y="304.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">grid</text><rect x="322.0" y="311.0" width="300.0" height="120.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="322.0" y="447.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">dynamic: 5 windows balance to</text><text x="322.0" y="461.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">3 × 2; the last fills its row</text><rect x="326.0" y="315.0" width="94.7" height="54.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="373.3" y="346.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="424.7" y="315.0" width="94.7" height="54.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="472.0" y="346.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="523.3" y="315.0" width="94.7" height="54.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="570.7" y="346.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="326.0" y="373.0" width="94.7" height="54.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="373.3" y="404.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="424.7" y="373.0" width="193.3" height="54.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="521.3" y="404.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><text x="10.0" y="518.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">track</text><rect x="10.0" y="525.0" width="300.0" height="120.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="10.0" y="661.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">runs of the list become columns;</text><text x="10.0" y="675.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">where they break is an example</text><rect x="14.0" y="529.0" width="94.7" height="54.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="61.3" y="560.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="14.0" y="587.0" width="94.7" height="54.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="61.3" y="618.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="112.7" y="529.0" width="94.7" height="112.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="160.0" y="589.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="211.3" y="529.0" width="94.7" height="54.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="258.7" y="560.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="211.3" y="587.0" width="94.7" height="54.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="258.7" y="618.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><text x="322.0" y="518.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">floating</text><rect x="322.0" y="525.0" width="300.0" height="120.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="322.0" y="661.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">no slots: each window stays</text><text x="322.0" y="675.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">where you put it</text><rect x="472.0" y="537.0" width="126.0" height="60.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="565.0" y="568.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="412.0" y="567.0" width="120.0" height="60.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="450.0" y="610.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="337.0" y="591.0" width="90.0" height="45.6" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="382.0" y="617.8" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="526.0" y="591.0" width="81.0" height="48.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="566.5" y="619.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><rect x="340.0" y="534.6" width="126.0" height="50.4" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="403.0" y="563.8" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><text x="10.0" y="718.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">scrolling</text><rect x="14.0" y="729.0" width="243.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="135.5" y="789.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="260.9" y="729.0" width="247.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2" stroke-dasharray="4 3"/><text x="384.4" y="789.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="511.9" y="729.0" width="18.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2" stroke-dasharray="4 3"/><rect x="10.0" y="725.0" width="260.0" height="120.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><line x1="531.9" y1="785.0" x2="550.9" y2="785.0" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><polygon points="550.9,785.0 545.5,787.6 545.5,782.4" fill="currentColor" fill-opacity="0.8"/><text x="520.9" y="719.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.85">C D E</text><text x="10.0" y="861.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">one row of slots (auto: 95% of the screen). The heavy frame is the screen; focus moves the row under it.</text></svg>
</figure>

### set_mode

**Expects:**

- A space identifier (number or string).
- A layout mode: `bsp`, `stack`, `scrolling`, `monocle`, `grid`,
  `track`, or `floating`.

**Does:** sets the layout mode for the space. Every space
defaults to `bsp`.

:::unreleased
A Space made on the fly starts with the layout
[`set_new_space_mode`](#set_new_space_mode) names.
:::

Switching to `floating` while any window sits partly or fully
outside the screen's visible bounds less any bar strips on that
space, or entirely inside another window's frame (a monocle
stack), lays the space's windows out in the quit grid
(`quit.set_layout`, sized by `quit.set_grid_target_depth`);
otherwise nothing moves.

**Example:**

```lua
KiwiDesk.set_mode(1, "stack")
KiwiDesk.set_mode("music", "floating")
```

### cycle_mode

**Expects:** optionally a direction: `"prev"` or `"next"` (the
default) — exactly these, no `previous` alias, as `move_to_track`.

**Does:** moves the focused Space to the next layout in your
layout cycle list (see [`set_mode_cycle`](#set_mode_cycle)), or
to the previous one, the same way `set_mode` would. The list
wraps: after the last layout comes the first. A Space whose
layout is not in the list goes to the first layout on Next and
to the last on Previous. It never creates a Space.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+c", function()
    KiwiDesk.cycle_mode()
end)
```

### set_mode_cycle

**Expects:** a table of layout modes, in order — at least two,
each at most once.

**Does:** sets the layouts `cycle_mode` walks. The default is
`{ "bsp", "scrolling", "floating" }`.

It is stored like the shortcuts: `mode_cycle` in `gui.json` is
the list every profile uses, and a profile may keep its own,
which the **Layouts to cycle** row's **Applies to** writes. The
verb never reaches a file.

:::unreleased
A last argument says who gets it: [`profile` or `shared`](#profile-or-shared).
:::

**Example:**

```lua
KiwiDesk.set_mode_cycle({ "bsp", "stack", "monocle" })
```

### set_gap_global

**Expects:**

- A number (points), or a table with keys: `top`, `bottom`,
  `left`, `right`, `inner_horizontal`, `inner_vertical` (all
  optional; missing keys default to 10).

**Does:** sets gaps for all spaces, carved out of the layout;
bars and windows never overlap. An auto-hiding menu bar's strip
is reclaimed. On MacBooks with a notch, the camera housing
stays reserved.

The one exception is a bar set not to reserve its strip
([`space_bar.set_reserve`](#space_barset_reserve) and
[`app_bar.set_reserve`](#app_barset_reserve)), which draws over the windows.

A revealed `auto` or `hidden` bar draws over the windows too
([`space_bar.set_visibility`](#space_barset_visibility),
[Per-Layout App Bar Overrides](#per-layout-app-bar-overrides)).

**Example:**

```lua
-- One value for all gaps:
KiwiDesk.set_gap_global(10)

-- Per-edge control (missing keys default to 10):
KiwiDesk.set_gap_global({
    top = 4, bottom = 8, left = 12, right = 12,
    inner_horizontal = 6, inner_vertical = 6,
})
```

<figure>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 632 322" role="img" aria-label="From the screen border inward on a top-edge bar: outer margin, strip, inner margin, then the outer gap, with windows and inner gaps. A 16:10 screen, not to scale inside. Thin lines inside each band lead to labels on both sides and below, and never cross." font-family="-apple-system, system-ui, sans-serif"><text x="10.0" y="20.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">From the border inwards (a 16:10 screen, not to scale)</text><rect x="174.0" y="54.0" width="300.0" height="22.0" rx="0" fill="currentColor" fill-opacity="0.24"/><text x="324.0" y="69.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">the bars live here</text><line x1="174.0" y1="90.0" x2="474.0" y2="90.0" stroke="currentColor" stroke-opacity="0.4" stroke-width="1.2" stroke-dasharray="4 3"/><rect x="190.0" y="106.0" width="131.4" height="106.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="255.7" y="164.0" font-size="14" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="337.4" y="106.0" width="120.6" height="46.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="397.7" y="134.0" font-size="14" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="337.4" y="166.0" width="120.6" height="46.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="397.7" y="194.0" font-size="14" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="174.0" y="40.0" width="300.0" height="188.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><path d="M183.5 43.5H188.5M186.0 43.5V50.5M183.5 50.5H188.5" fill="none" stroke="currentColor" stroke-opacity="0.6" stroke-width="1"/><polyline fill="none" stroke="currentColor" stroke-opacity=".4" stroke-width=".8" points="183.5,47.0 168.0,47.0 155.0,43.0"/><text x="152.0" y="42.0" font-size="11" text-anchor="end" fill="currentColor" fill-opacity="1" font-weight="600">outer margin</text><text x="152.0" y="56.0" font-size="11" text-anchor="end" fill="currentColor" fill-opacity="0.8">kiwishelf.set_outer_margin</text><path d="M183.5 79.5H188.5M186.0 79.5V86.5M183.5 86.5H188.5" fill="none" stroke="currentColor" stroke-opacity="0.6" stroke-width="1"/><polyline fill="none" stroke="currentColor" stroke-opacity=".4" stroke-width=".8" points="183.5,83.0 168.0,83.0 155.0,85.0"/><text x="152.0" y="84.0" font-size="11" text-anchor="end" fill="currentColor" fill-opacity="1" font-weight="600">inner margin</text><text x="152.0" y="98.0" font-size="11" text-anchor="end" fill="currentColor" fill-opacity="0.8">kiwishelf.set_inner_margin</text><path d="M459.5 57.5H464.5M462.0 57.5V72.5M459.5 72.5H464.5" fill="none" stroke="currentColor" stroke-opacity="0.6" stroke-width="1"/><polyline fill="none" stroke="currentColor" stroke-opacity=".4" stroke-width=".8" points="464.5,65.0 480.0,65.0 493.0,43.0"/><text x="496.0" y="42.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">strip</text><text x="496.0" y="56.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">kiwishelf.set_thickness</text><path d="M459.5 93.5H464.5M462.0 93.5V102.5M459.5 102.5H464.5" fill="none" stroke="currentColor" stroke-opacity="0.6" stroke-width="1"/><polyline fill="none" stroke="currentColor" stroke-opacity=".4" stroke-width=".8" points="464.5,98.0 480.0,98.0 493.0,85.0"/><text x="496.0" y="84.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">outer gap, top</text><text x="496.0" y="98.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">set_gap_global: top</text><path d="M178.0 167.1V172.1M178.0 169.6H186.5M186.5 167.1V172.1" fill="none" stroke="currentColor" stroke-opacity="0.6" stroke-width="1"/><polyline fill="none" stroke="currentColor" stroke-opacity=".4" stroke-width=".8" points="178.0,169.6 155.0,169.6"/><text x="152.0" y="166.6" font-size="11" text-anchor="end" fill="currentColor" fill-opacity="1" font-weight="600">outer gap, left</text><text x="152.0" y="180.6" font-size="11" text-anchor="end" fill="currentColor" fill-opacity="0.8">left</text><path d="M461.5 124.2V129.2M461.5 126.7H470.0M470.0 124.2V129.2" fill="none" stroke="currentColor" stroke-opacity="0.6" stroke-width="1"/><polyline fill="none" stroke="currentColor" stroke-opacity=".4" stroke-width=".8" points="470.0,126.7 493.0,126.7"/><text x="496.0" y="123.7" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">outer gap, right</text><text x="496.0" y="137.7" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">right</text><path d="M439.5 155.5H444.5M442.0 155.5V162.5M439.5 162.5H444.5" fill="none" stroke="currentColor" stroke-opacity="0.6" stroke-width="1"/><polyline fill="none" stroke="currentColor" stroke-opacity=".4" stroke-width=".8" points="444.5,159.0 480.0,159.0 493.0,173.0"/><text x="496.0" y="170.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">inner gap between rows</text><text x="496.0" y="184.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">inner_vertical</text><path d="M415.5 215.5H420.5M418.0 215.5V224.5M415.5 224.5H420.5" fill="none" stroke="currentColor" stroke-opacity="0.6" stroke-width="1"/><polyline fill="none" stroke="currentColor" stroke-opacity=".4" stroke-width=".8" points="420.5,220.0 480.0,220.0 493.0,226.0"/><text x="496.0" y="223.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">outer gap, bottom</text><text x="496.0" y="237.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.8">bottom</text><path d="M324.9 191.5V196.5M324.9 194.0H333.9M333.9 191.5V196.5" fill="none" stroke="currentColor" stroke-opacity="0.6" stroke-width="1"/><polyline fill="none" stroke="currentColor" stroke-opacity=".4" stroke-width=".8" points="329.4,195.0 329.4,242.0"/><text x="329.4" y="255.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1" font-weight="600">inner gap between columns</text><text x="329.4" y="269.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.8">inner_horizontal</text><text x="10.0" y="290.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">The heavy frame is the area macOS leaves usable. An edge with no reserved bar has only its outer gap.</text><text x="10.0" y="305.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">One bar stands for both bars.</text></svg>
</figure>

### set_gap_override

**Expects:**

- A space identifier.
- A number or per-edge table, same shape as `set_gap_global`.

**Does:** overrides the global gap for one space. Pass `0` for a
fullscreen feel.

**Example:**

```lua
KiwiDesk.set_gap_override("browser", 0)
KiwiDesk.set_gap_override("editor", {
    top = 20, bottom = 20, left = 20, right = 20
})
```

### set_min_window_size

**Expects:** a width in points, then optionally a height in
points and a layout: `stack`, `grid`, `track`, `bsp`,
`scrolling` or `floating`. Without a height the width serves
both; a layout may stand in the height's place.

**Does:** no window is shrunk below this width or height
([When windows no longer fit](#when-windows-no-longer-fit)). Without a layout it sets every layout; with one, only
that layout. Scrolling applies only the axis it scrolls along,
and Floating's value bounds every floating window. Monocle
keeps no minimum.

:::unreleased
Scrolling applies the other axis too, to the windows that share a column
or row.
:::

**Example:**

```lua
KiwiDesk.set_min_window_size(300)            -- every layout
KiwiDesk.set_min_window_size(220, 160, "grid")
KiwiDesk.set_min_window_size(480, "scrolling")
```

### set_min_window_size_override

**Expects:** a space identifier, a width in points, then
optionally a height in points. Without a height the width serves
both.

**Does:** gives one Space its own minimum window size, which
replaces whatever value its layout has in
[`set_min_window_size`](#set_min_window_size), floating windows
included. The value stays with the Space when the Space moves to
another screen. Monocle still keeps no minimum. The quit gather
lays windows out per screen and keeps Floating's value.

**Example:**

```lua
KiwiDesk.set_min_window_size_override("monitoring", 220, 160)
```

### set_resize_step

**Expects:** a number (points).

**Does:** sets the magnitude the **Grow** / **Shrink**
keybindings nudge the layout by (default 50). The Shortcuts
page authors the four per-axis bindings as
`resize("x"|"y", ±step)` from this value. Moves no window
on its own; it takes effect the next time such a binding fires.

**Example:**

```lua
KiwiDesk.set_resize_step(75)
```

### reset_layout_sizing

**Expects:** optionally a space id, or `"all"`. Nothing means
the active space.

**Does:** returns the space's **sizing** — what `resize` and
mouse resizes accumulate — to what your profile (or `init.lua`)
set; `"all"` does it on every space at once. Cleared: the BSP
split ratios, the stack master ratio and the scrolling slot
size (the session layer described under [resize](#resize)),
the stack column's per-window weights and the track weights.
Kept: everything you configured — a per-space override's ratio
or slot size (`bsp.set_ratio_h_override`, the Settings override
editor) is what the space returns to, and a space with no
override lands on the global — and everything that is
structure: the layout mode, the BSP strategy, the master count,
orientation and stack position, the
scrolling anchor and orientation, the track axis and limit, a
grid's columns and rows, new-window placement. Retiles at once. Bind it from
`init.lua` or the Shortcuts ▸ Personal ▸ Lua bindings drawer.

A grid's column and row sizes from `resize` are sizing too, and
return to the weights `grid.set_column_weight` and
`grid.set_row_weight` set.

:::unreleased
It also clears the shares of windows in a shared Scrolling column.
:::

`⌃⌥R` runs it on the active space by default, listed as **Reset
sizes in this Space** under Shortcuts ▸ Built-in ▸ Size & float.
`"all"` has no default key.

The session layer is kept per macOS Desktop and profile
([resize](#resize)): a space id, or nothing, resets that Space on
the Desktop its screen shows under the profile live there — a Space
with no screen, on every Desktop; `"all"` resets every Space on
every Desktop. It also clears the length a grow along a run kept
([resize](#resize)).

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+equal", function()
    KiwiDesk.reset_layout_sizing("all")
end)
KiwiDesk.reset_layout_sizing("mail")
KiwiDesk.reset_layout_sizing("all")
```

### undo_layout

**Expects:** nothing.

**Does:** takes back the last change to the active space's
arrangement — a swap, a move, a resize, a layout change or a
drag — and puts its windows' order, sizes and layout back. Each
space keeps its own history of about 20 steps for the session.
One key press is one step, whatever its binding runs, a held key
with it; presses of the same key, or calls of the same command,
less than a second apart are one step too, so a burst of `⌃⌥C`
comes back to the layout you started on. A window moved to
another space is one step on both spaces, so undo from either
one sends it back while it is still the last step on both.

Focus, scrolling, a Maximize and a floating window's position
and size are not part of it. A change it did not record — a
Desktop switch, a profile load, a config reload — makes the next
undo fail and clears that space's history.

A window closing keeps the history: it leaves every stored step,
and a step that only moved it is gone. A new window keeps it too,
joining each earlier step where its placement put it, beside the
same window or at the start or end, and at the end of a step that
lacks that window. A window that comes back from another
Desktop, a window Track's new-window rule places, or a window
opening or closing while a drag or a held key is still going,
still clears the history.

A minimize keeps the history the way a close does, and a window
coming back from the Dock joins each earlier step the way a new
window does. So after KiwiHub's swap with a minimized window, undo
takes back the change made before the swap.

:::unreleased
A window coming back to the space it was minimized in takes its old
place in every earlier step instead.
:::

Hiding an app (⌘H, or Hide Others) keeps the history too: its
windows leave every stored step. When the app comes back, each
window takes its old place in every step, counted among that
step's windows, or the end where the step has fewer.

Switching tabs, opening a new tab, or closing the active one in
an app with native tabs (Finder, Terminal) keeps the history too:
every stored step follows the tab that now stands in the window's
place.

A failed or empty undo from a key plays the refusal
sound when [`set_refusal_sound`](#set_refusal_sound) is on; a
CLI or Lua caller gets the reason.

`⌃⌥Z` runs it by default, listed as **Undo layout change** under
Shortcuts ▸ Built-in ▸ Size & float. The default sits on the key
that types Z on the keyboard layout active when it is added, or on
the US Z key where that layout types no Z, and then stays on that
key.

**Example:**

```lua
KiwiDesk.undo_layout()
```

### redo_layout

**Expects:** nothing.

**Does:** makes again the change [`undo_layout`](#undo_layout)
took back. Any new change to the space clears what redo could
make again. `⌃⌥⇧Z` runs it by default, on the same key as undo,
listed as **Redo layout change**.

**Example:**

```lua
KiwiDesk.redo_layout()
```

### set_swap_skips_cascade

**Expects:** `true` or `false` (default `true`).

**Does:** how a directional `swap` behaves when the focused
window sits in an overflow
[cascade](#when-windows-no-longer-fit). `true`: the swap skips
the windows piled with it and trades with the tiled neighbor
*outside* the pile in that direction, doing nothing when there
is none. `false`: the swap trades with whichever piled window
lies that way. Global (per profile, all spaces); `focus` is not
affected. No Settings toggle.

**Example:**

```lua
KiwiDesk.set_swap_skips_cascade(true)
```

### set_float_placement

**Expects:** `"center"` (default) or `"keep"`.

**Does:** where a window lands when `make_floating` or a
`toggle_floating` that lands on floating turns it from tiled to
floating, or when a move command (`move_to_space`, a quick drop
on the Space Bar, a Desktop move that re-files it) moves a tiled
window into a floating-mode Space, or when a `float_rules` entry
you add starts floating a window that was tiled (a window a rule
floats as it opens keeps the frame its app gave it); a window
still being dragged
lands where you drop it. `"center"`: it
is centered in the area of its screen
clear of the menu bar and any App/Space Bar, at a size measured
from that area: two thirds of the short side, and along the long
side a third, at least 800 pt but never more than 1.25 times the
short-side span (so under 800 pt on a short screen). A landscape
screen gets a tall window; a portrait one gets a wide one. An app
that will not go that small, or that large, keeps its own limit.
Where another floating window on that Space already sits at the
center, the new one steps down and to the right, like a stack of
cards, as long as the step still fits on the screen.
A window floated again after you tiled it returns to the frame it
last floated at, while that frame is still on the same screen;
KiwiDesk forgets it when the window closes, its app quits or
KiwiDesk quits.
`"keep"`: the window keeps the frame it had in the layout. Never fires on `make_tiled`
or a window already floating, including one on a
floating-mode Space. Global (per profile, all spaces); no Settings
toggle. Replaces `set_float_nudge`: a saved setting that had the
nudge off becomes `"keep"`, while an `init.lua` call to
`set_float_nudge` fails naming this verb and must be renamed.

[`set_float_size`](#set_float_size) replaces that measured size with
one you choose. Either size is at least the Floating layout's
[`set_min_window_size`](#set_min_window_size).

**Example:**

```lua
KiwiDesk.set_float_placement("keep")
```

### set_float_size

**Expects:** a width and a height in points, both positive; or
nothing.

**Does:** the size a window takes when [`set_float_placement`](#set_float_placement)'s
`"center"` places it, in place of the size measured from its screen.
The frame a window last floated at still comes first. A size larger
than its screen clear of the bars is cut to fit, and
app limits apply as they do to the measured size. With nothing, the
measured size comes back.
It is also what [`size_floating`](#size_floating) takes with no
arguments. Global (per profile, all spaces); no Settings toggle.

**Example:**

```lua
KiwiDesk.set_float_size(1100, 800)
```

### set_float_scale_on_display_change

**Expects:** `true` or `false` (default `true`).

**Does:** whether a floating window re-anchored across screens
also scales its **size**. `true`: a float that crosses to a
differently sized screen is scaled by the per-axis ratio of
the two screens — half of a 4K screen becomes half of a 1080p
one — as well as re-anchored to the same relative spot. Applies
wherever a float crosses screens (`move_to_space`, moving a
space to another screen, a screen-change sweep), and to
windows floating only because their space is in floating mode.
The result stays fully on screen and clear of any App/Space
Bar. `false` keeps the exact pixel size across screens: a
too-wide window then overflows the edge of a smaller screen
(macOS clamps a window's height but not its width), and the
window keeps its aspect ratio between screens of different
aspect ratios (16:9 → 16:10). Global (per profile, all spaces);
no Settings toggle.

**Example:**

```lua
-- keep a float's exact pixel size across screens
KiwiDesk.set_float_scale_on_display_change(false)
```

### set_refusal_sound

**Expects:** `true` or `false` (default `false`).

**Does:** whether a blocked action's on-window message also
plays the system alert sound (#184, #1255). Every refusal draws
— a size limit reached, a layout with nothing to resize, a zone
with no such axis, a sticky window that cannot be swapped. A
refusal that could not draw — a sticky mark switched off, a
window with no overlay — stays silent.

Only hotkey fires cue; the same command over CLI/IPC stays
silent.

A refused or empty [`undo_layout`](#undo_layout) or
[`redo_layout`](#redo_layout) draws nothing: the sound is its only
cue.

A held chord stops silently at a limit: it neither draws nor sounds.
A fresh press there does both.

A refusal only the app can give — [`new_window`](#new_window)
finding no New Window, [`close_window`](#close_window) no close
button — draws without the sound: it arrives after the app
answers, when the hotkey fire is over.

The retired `resize.feedback` key is dropped by the one-shot
migration, its value not carried across.

The GUI twin is **General ▸ Play a sound when an action is
blocked**. The setting is app-wide: it is stored in
`gui.json` as `refusal.sound`, no profile carries it, and
loading a profile never changes it. A GUI-managed setup takes
it once from the first saved profile loaded after the upgrade,
and then removes it from every profile file
([#1741](https://github.com/KiwiCanopy/KiwiDesk/issues/1741)).

The verb changes the running value only: it never reaches
`gui.json`, so the General row's value returns the next time
KiwiDesk loads its config.

:::unreleased
From the CLI or an AI app,
[`keep_settings`](cli.md#raw-ipc-protocol) stores the running value
of any app-wide setting in `gui.json`.
:::

In a Lua-owned setup, `init.lua` is
where it is kept, and the General row is greyed. **Adopt into
Visual Editor…** keeps the value `init.lua` set.

**Example:**

```lua
KiwiDesk.set_refusal_sound(true)
```

### set_space_history

**Expects:** `"per_screen"` or `"all_screens"` (default
`"per_screen"`).

**Does:** which visits [`focus_space_back` and
`focus_space_forward`](#focus_space_back--focus_space_forward)
walk. `per_screen` keeps one history per screen and steps the
screen the focused window is on; `all_screens` keeps one history
across every screen, so going back may move you to another
screen. With one screen the two are the same.

On a screen [split into areas](#set_display_areas), `per_screen`
keeps one history per area and steps the area the focused window
is in.

[`focus_space_last`](#focus_space_last) reads the same history.

It is stored like the shortcuts: `space_history` in `gui.json` is
the value every profile uses, and a profile may keep its own,
which the Settings row's **Applies to** writes. The verb never
reaches a file.

:::unreleased
A last argument says who gets it: [`profile` or `shared`](#profile-or-shared).
:::

**Example:**

```lua
KiwiDesk.set_space_history("all_screens")
```

### set_focus_wrap

**Expects:** `"off"`, `"this_screen"` or `"all_screens"`
(default `"all_screens"`).

**Does:** what [`focus`](#focus) does at the last window in the
pressed direction, in every layout.

[`swap`](#swap) follows it too, going round to where focus would
land: a row pushes, a geometric layout trades. Under
`all_screens` a row's window moves over to the next screen and
nothing comes back.

- `off`: focus stops there; the ring bumps toward the edge and
  the command fails with `no window <direction> of focus`.
- `this_screen`: focus wraps to the window at the opposite edge
  of the same screen — in BSP, Stack and Grid the nearest one in
  the same row or column; in Scrolling, Monocle and Track the
  far end of the order. A Floating Space stops at its last
  window.
- `all_screens`: focus continues to the window nearest the
  entering edge on the next screen that way, switching to the
  Space that screen shows. Past the last screen it wraps to the
  farthest screen on the other side. A screen counts only where
  it overlaps the focused window's row (←/→) or column (↑/↓); a
  screen showing no window is skipped. With one screen it works
  like `this_screen`.

In Scrolling and Monocle the edge is the end of the window
order, not the screen edge, and a Stack or Track run that hides
windows is walked to its end first. A wrap within the screen
that lands back in the same run goes to the run's far end, even
a window the run hides. The pointer follows the
crossing like any
[Space switch onto another screen](#focus_space).

:::unreleased
Across a shared Scrolling column the edge is the column's end, and
`this_screen` goes round inside the column.
:::

It also decides whether
[`focus_space_previous` / `focus_space_next`](#focus_space_previous--focus_space_next)
and the ⌃⌥⌘ + scroll step wrap at a screen's first and last
Space.

It is stored like the Space history: `focus_wrap` in `gui.json`
is the value every profile uses, and a profile may keep its own,
which the **Wrap around** row's **Applies to** under Shortcuts ▸
Built-in ▸ Focus writes. The verb never reaches a file.

:::unreleased
A last argument says who gets it: [`profile` or `shared`](#profile-or-shared).
:::

It replaces the retired `scroll.set_wrap_focus`,
`monocle.set_wrap_focus` and `track.set_wrap_focus`; a call to
one is reported in Config Issues naming this verb.

**Example:**

```lua
KiwiDesk.set_focus_wrap("this_screen")
```

### set_desktop_cue

**Expects:** `true` or `false` (default `true`).

**Does:** whether a Desktop switch KiwiDesk performs — such as
[`focus_desktop`](#focus_desktop) or
[`move_to_desktop_and_follow`](#move_to_desktop_and_follow) —
shows a plate in the middle of the screen that switched: the
Desktop's Mission Control number ([how Desktops are
numbered](spaces-and-desktops.md#how-desktops-are-numbered)), a
dot for each Desktop on that screen with the current one filled,
and the profile a [Desktop binding](#bind_profile_to_desktop)
loaded, if one did (#2142). It takes no focus or click, fades
after about a second, and stays away from a screen showing a
full-screen app or a presentation. A swipe or Mission Control
switch shows nothing; macOS animates those itself.

Where KiwiDesk switches by macOS's own shortcut
([`focus_desktop`](#focus_desktop)), no plate shows and the Settings
row is absent.

On a second screen the plate's number continues the count from
the first screen, as Mission Control's does: the second screen's
first Desktop can read 7.

The GUI twin is **Shortcuts ▸ Built-in ▸ macOS Desktops ▸ Show
the Desktop's number after a switch**. Like
[`set_refusal_sound`](#set_refusal_sound), the setting is
app-wide, stored in `gui.json` as `desktop.cue`; the verb
changes the running value only.

**Example:**

```lua
KiwiDesk.set_desktop_cue(false)
```

### set_hyper_key

**Expects:** a key name, or `off` (default `off`): `caps_lock`,
`left_command` / `right_command`, `left_option` /
`right_option`, `left_control` / `right_control`, `left_shift`
/ `right_shift`, or `f1` … `f20`.

**Does:** turns that key into the Hyper modifier, `hyper` in a
combo (`"hyper+h"`), drawn ✦ (#1870). KiwiDesk remaps the key
while it manages your windows and gives it back when it stops or
quits, so the key stops doing its own job meanwhile — Caps Lock
types no capitals, Right ⌘ is no longer ⌘. Left and right are different keys here. Hyper
needs no Input Monitoring, and a shortcut on Hyper alone collides
with nothing; combined with ⌘, ⌥ or ⌃, an enabled macOS shortcut on
the same keys still wins. If a key mapping KiwiDesk did not set is already in place
(another remapping tool, `hidutil` by hand), the verb refuses
and leaves it alone.

KiwiDesk re-checks the mapping when the Shortcuts page opens, when
the **Hyper key** row records the key it already holds, when
Settings saves and after a wake or an unlock (#3550): a mapping
that vanished is set again, and another tool's mapping turns Hyper
off as above. Nothing else watches it, so a mapping another tool
breaks in between stays broken until one of those happens, the
verb runs, Take Over is pressed or KiwiDesk starts managing
windows again.

Save **⌃⌥Space**, which a KiwiDesk row wins; on **⌃Space** the row
and macOS both answer
([Modifiers and Keys](#modifiers-and-keys)).

When that mapping is exactly the one KiwiDesk would write for the
chosen key, the Hyper key row's **Take Over** and
[`take_over_hyper_remap`](cli.md#commands) make it KiwiDesk's.

While no shortcut in the active layer uses `hyper`, pressing the
key does nothing and draws a short note saying so.

A gesture whose keys hold `hyper` counts as a use too, so the
press draws no note ([Gestures](#gestures)).

The GUI twin is the **Hyper key** row in **Shortcuts ▸ Built-in ▸
Modifier keys**, a recorder that takes one key — left and right
apart. Like
[`set_desktop_cue`](#set_desktop_cue), the setting is app-wide,
stored in `gui.json` as `hyper.key`; the verb changes the running
value only.

**Example:**

```lua
KiwiDesk.set_hyper_key("caps_lock")
KiwiDesk.bind("hyper+h", function() KiwiDesk.focus("left") end)
```

### set_modifier_sides

**Expects:** `true` or `false` (default `false`).

**Does:** `true` makes a shortcut written with a side keep that
side: `rcmd+h` fires from the right ⌘ alone, `lcmd+h` from the left
one; the spellings are under [Modifiers and Keys](#modifiers-and-keys).
A shortcut without a side fires from either. A shortcut with a side
and one without it on the same keys both work: the sided one on its
side, the other on the other side.

`false` fires every shortcut from either side, sides written or
not. Nothing is rewritten, so turning it on again brings the sides
back. Two shortcuts that then fall on the same keys, such as
`lcmd+h` and `rcmd+h`, are a conflict, and only one of them works.

To tell the sides apart, KiwiDesk reads key presses, but only while
this is `true` and at least one shortcut keeps a side, and it acts
only on the shortcuts on those keys. If macOS refuses that
(Accessibility not granted), those shortcuts fire from either side,
as with `false`. They fire once per press when held
([resize](#resize)).

A [modifier tap](#modifiers-and-keys) is read the same way whatever
this says: while one is bound, KiwiDesk also reads modifier changes
and clicks, and acts only on the taps.

A [key sequence](#define_sequence) is read the same way whatever
this says: while one is defined, KiwiDesk reads key presses and
clicks, takes its leader and, while a sequence is open, every key
press but macOS's own shortcuts, and acts on nothing else.

For a moment after it moves a window, KiwiDesk also notes when a
shortcut or Return was last pressed, never which one, so that a
⌘Tab right after it moved a window is not taken for the app
focusing itself
([accepted limitations](accepted-limitations.md)). It needs
Accessibility alone.

A shortcut on **⌘⇥**, **⇧⌘⇥** or **⌘Space** is read the same way
whatever this says: while one is bound, KiwiDesk reads key presses,
and acts only on its own shortcuts.

The GUI twin is **Tell left and right modifiers apart** in
**Shortcuts ▸ Built-in ▸ Modifier keys**. Like
[`set_hyper_key`](#set_hyper_key), the setting is app-wide, stored
in `gui.json` as `modifier.sides`; the verb changes the running
value only.

**Example:**

```lua
KiwiDesk.set_modifier_sides(true)
KiwiDesk.bind("lalt+space", function()
    KiwiDesk.focus_or_spawn("com.mitchellh.ghostty")
end)
KiwiDesk.bind("ralt+space", function()
    KiwiDesk.focus_or_spawn("com.apple.Safari")
end)
```

### set_space_transition

**Expects:** `"slide"`, `"show"` or `"none"` (default `"slide"`).

**Does:** sets how an explicit Space switch —
[`focus_space`](#focus_space) and the Space history and order
steps, a [move-and-follow](#move_to_space_and_follow), Open or
Focus onto another Space or a launch follow — shows itself on the
screen that switched:

- `"slide"`: the plate slide. A plate with its app's icon fades in
  over each window on that screen, the plates slide as one strip
  one screen toward the new Space — across when the Space Bar's
  edge is the top or bottom, up or down when it is a side — and
  fade out over the windows that arrive. The windows themselves
  move once each, under the plates. The plates wear KiwiHub's
  glass
  ([`set_shortcut_panel_liquid_glass`](#set_shortcut_panel_liquid_glass)),
  tinted by the shelf's fill as
  [`kiwishelf.set_tint_hub_and_plates`](#kiwishelfset_tint_hub_and_plates)
  says, and otherwise dark where Settings' Appearance is.
  With Reduce Motion on, a switch shows the Space as `"show"`
  does, the stored value staying `"slide"`. Over a full-screen app
  or a presentation the screen changes at once, with no plate.
- `"show"`: the screen changes at once, and a plate in its middle
  shows the Space's name or number and its layout's symbol, whether
  or not that screen draws a Space Bar, and never over a
  full-screen app or a presentation. A switch picked on the Space
  Bar — a Space, a glyph or a list row — shows no plate; `"slide"`
  still slides there (#2591). It takes no focus or click
  and fades after about a second; with Reduce Motion on it appears
  and leaves without the fade.
- `"none"`: the screen changes at once.

The [scroll Space step](#scroll-focus-and-space-step) has its own
choice, [`set_space_scroll_transition`](#set_space_scroll_transition).

The GUI twin is **Looks &amp; Animations ▸ Switching Spaces ▸
Space switches**, which neither Reduce Motion nor the **Animate
windows** switch greys. Like [`set_desktop_cue`](#set_desktop_cue),
the setting is app-wide, stored in `gui.json` as
`space.transition`; the verb changes the running value only. It
replaces `set_space_cue`, `animations.set_space_change` and
`animations.set_on_space_change`, which are refused, naming it; a
stored `space.cue` that was on becomes `"slide"`, and one that was
off `"none"`.

macOS Desktop switches are never animated in either direction (see
[Accepted limitations](accepted-limitations.md)).

**Example:**

```lua
KiwiDesk.set_space_transition("show")
```

### set_space_scroll_transition

**Expects:** `"slide"`, `"show"` or `"none"` (default `"slide"`).

**Does:** sets how the
[scroll Space step](#scroll-focus-and-space-step) shows itself,
apart from every other Space switch. The three values mean what
they mean for [`set_space_transition`](#set_space_transition), and
with Reduce Motion on `"slide"` shows the Space there too. So a
press can switch at once while a swipe still slides:
`set_space_transition("none")` beside the default here.

The GUI twin is **Looks &amp; Animations ▸ Switching Spaces ▸ Step
between Spaces (mouse or trackpad)**. The setting is app-wide, stored in
`gui.json` as `space.scroll_transition`; the verb changes the
running value only. Neither `set_space_transition` nor a stored
`space.transition` sets it.

**Example:**

```lua
KiwiDesk.set_space_transition("none")
KiwiDesk.set_space_scroll_transition("slide")
```

### set_space_slide_duration

**Expects:** a number (milliseconds, clamped 150–1000; default
`400`).

**Does:** sets the pace of the plate slide
([`set_space_transition`](#set_space_transition)): how long the
plates take to slide to the new Space. Their fades keep fixed
lengths whatever the pace: 80 ms in, 300 ms out. It has
no effect where no slide plays, as while Reduce Motion is on. Window motion keeps its own pace
([animations.set_duration](#animationsset_duration)). Read at the
next switch.

The GUI twin is **Looks &amp; Animations ▸ Switching Spaces ▸
Slide duration**, grey while no slide would play. The
setting is app-wide, stored in `gui.json` as
`space.slide_duration`; the verb changes the running value only.
It replaces `animations.set_space_change_duration`, which is
refused, naming it.

The Slide duration row is gone, and no Settings row sets the length
alone: the speed preset in **Looks &amp; Animations ▸ Animations ▸
Animation speed** writes it with the other lengths
([Animation Cascade](#animation-cascade)).

A slide plays where [`set_space_transition`](#set_space_transition),
or for the scroll step
[`set_space_scroll_transition`](#set_space_scroll_transition), is
`"slide"`.

**Example:**

```lua
KiwiDesk.set_space_slide_duration(450)
```

### set_mode_cue

**Expects:** `true` or `false` (default `true`).

**Does:** whether [`cycle_mode`](#cycle_mode) shows a plate in
the middle of the focused Space's screen: your layout cycle list
(see [`set_mode_cycle`](#set_mode_cycle)) as a ring of layout
symbols, the first at the top and the rest clockwise, with the
layout the Space landed on large in the centre and its name
under it (#2144). Pressing again while the plate is up moves the
next layout from its place on the ring into the centre and the
previous one back out; with Reduce Motion on, it jumps. It takes
no focus or click, fades after about a second, and stays away
from a screen showing a full-screen app or a presentation. Only
`cycle_mode` shows it — [`set_mode`](#set_mode) and the Layout
menu do not.

Like [`set_desktop_cue`](#set_desktop_cue), the setting is
app-wide, stored in `gui.json` as `mode.cue`; the verb changes
the running value only.

**Example:**

```lua
KiwiDesk.set_mode_cue(false)
```

### set_new_space_mode

:::unreleased
**Expects:** a layout mode: `"bsp"` (default), `"stack"`,
`"scrolling"`, `"grid"`, `"monocle"`, `"track"` or `"floating"`.

**Does:** sets the layout a Space made on the fly starts with. That is
one from **New Space**, [`new_space`](#new_space) or
[`new_lineup`](#new_lineup), and one a command makes by naming a Space
that does not exist, such as [`focus_space`](#focus_space). A Space that
exists keeps its layout, and so does one made with a layout of its own,
as [`create_space`](#create_space) can.

Other Spaces do not follow it. One added in Settings, one `init.lua`
makes while it loads and one an app rule makes start in BSP. One
KiwiDesk makes for a screen that has none takes the layout that suits
the screen.

The setting is app-wide, stored in `gui.json` as `space.new_mode`; the
verb changes the running value only. Settings has no row for it.

**Example:**

```lua
KiwiDesk.set_new_space_mode("stack")
```
:::

### set_shortcut_panel_liquid_glass

**Expects:** `true` or `false` (default `true`).

**Does:** lays a macOS&nbsp;26 Liquid Glass material over the
shortcuts panel, the one ⌃⌥K opens (#1307). Off, or below
macOS&nbsp;26, the panel draws `.regularMaterial`. The panel's
glass is untinted: it draws `.regular` where the bars draw
`.clear`, and no Fill reaches it (#1295).

That holds while
[`kiwishelf.set_tint_hub_and_plates`](#kiwishelfset_tint_hub_and_plates)
is off. On, its default, KiwiHub draws `.clear` glass wearing the
shelf's fill (#2569). The Space, Desktop and layout plates read
this leaf too, and draw `.regularMaterial` while it is off.

While this is off, and below macOS 26, KiwiHub and those plates
still wear the shelf's fill where
[`kiwishelf.set_tint_hub_and_plates`](#kiwishelfset_tint_hub_and_plates)
is on, flat over that material.

The shortcuts panel is a side of [KiwiHub](#kiwihubshow), so this
leaf sets the material of all of KiwiHub — the window switcher,
the shortcuts panel and the view picker.

Stored as `shortcut_panel.liquid_glass` in the profile, so a
profile switch can change the panel's material.

The slow-boot notice reads this leaf too: it draws its capsule
in the same material (#1715).

The plates a Space switch slides
([`set_space_transition`](#set_space_transition)) read this leaf
too, and keep it untinted while
[`kiwishelf.set_tint_hub_and_plates`](#kiwishelfset_tint_hub_and_plates)
is off; `set_space_switch_liquid_glass` is
refused, since they have no leaf of their own.

Also stood down while macOS's Reduce transparency is on, the
stored value untouched
([Liquid Glass](#kiwishelfset_liquid_glass)).

The GUI twin is the one **Liquid Glass** switch on Colours
&amp; Animations;
[kiwishelf.set_liquid_glass](#kiwishelfset_liquid_glass) says
what it writes.

**Example:**

```lua
KiwiDesk.set_shortcut_panel_liquid_glass(true)
```

### Space Identity

Spaces are identified by **strings or numbers** — `1` and `"1"`
are the same space, `"code"` and `"Code"` are not. Screens
carry no layout; windows live in spaces, and spaces are mapped
to screens (see *Profiles & Screens* below). A space is
renamed in place from the Settings app's **Spaces** section; the
rename is persisted and follows the id everywhere it is used —
its layout mode, app rules, screen pins, and any keybindings.

:::unreleased
Where another profile still has a space of the old name, the app
rules, gestures and keybindings the two share stay as they are there,
and the renamed profile gets its own. Renaming a lineup works the same
way.
:::

When `init.lua`
[owns the config](#what-coexists-with-the-settings-app-and-what-doesnt),
the order in which its run first refers to each Space through a
KiwiDesk call is the Space order, on every load. An active profile's
order still wins.

:::unreleased
A Space `init.lua` never refers to keeps its place behind the Space it
stands behind.
:::

### How inactive spaces hide their windows

Switching spaces parks the other spaces' tiled windows in a
corner of their screen — [Parking is not a Desktop
move](spaces-and-desktops.md#parking-is-not-a-desktop-move)
owns the model.

How the switch shows itself — the plate slide, at once with a
plate naming the Space, or at once — is
[`set_space_transition`](#set_space_transition).

The scroll Space step's is
[`set_space_scroll_transition`](#set_space_scroll_transition).

Focusing a hidden window (cmd+tab) pulls its space forward.
Floating windows, picture-in-picture included, are never parked
and stay visible across all spaces.

**Minimizing** a window removes it from its space. Restoring it
— from the Dock, or via [`focus_or_spawn`](#focus_or_spawn) when
the app has nothing left on screen — opens it in the space you
are on at that moment (an `app_rules` entry
for its app still wins). **Hiding** an app (cmd+H, or an app
that hides itself on the red X) releases its tiles, and
unhiding returns its windows to the space they came from.

:::unreleased
A window restored in the space it was minimized in takes its old place
in the layout, with its own size and Track column: a Stack master takes
the master area back. In any other space it opens as a new window. When
KiwiDesk restarts itself meanwhile, as for an update, the window comes
back behind the others, with its own size. After a quit or a crash it
opens as a new one.
:::

With **multiple screens**, how to arrange them so parked
windows stay off the neighbour is [With more than one
screen](spaces-and-desktops.md#with-more-than-one-screen).

## Per-Layout Tuning

### bsp.set_strategy

**Expects:** `"longest_side"` or `"alternating"` (default
`alternating`).

**Does:** sets the BSP split strategy. `alternating` alternates
horizontal then vertical by depth; `longest_side` cuts the
longer side of each region, which keeps windows square-ish.

**Example:**

```lua
bsp.set_strategy("longest_side")
```

<figure>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 632 424" role="img" aria-label="BSP: how the flat list becomes splits under the alternating and longest_side strategies, and one shared ratio across all side-by-side splits." font-family="-apple-system, system-ui, sans-serif"><text x="10.0" y="20.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">bsp: the list 1 2 3 4 5 walks inward, one split per window</text><text x="10.0" y="39.0" font-size="11.5" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">Ultrawide, alternating (default)</text><rect x="14.0" y="48.0" width="144.0" height="118.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="86.0" y="111.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">1</text><rect x="162.0" y="48.0" width="144.0" height="57.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="234.0" y="80.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">2</text><rect x="162.0" y="109.0" width="70.0" height="57.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="197.0" y="141.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">3</text><rect x="236.0" y="109.0" width="70.0" height="26.5" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="271.0" y="126.2" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">4</text><rect x="236.0" y="139.5" width="70.0" height="26.5" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="271.0" y="156.7" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">5</text><rect x="10.0" y="44.0" width="300.0" height="126.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="10.0" y="186.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">Side by side, then stacked, by depth.</text><text x="322.0" y="39.0" font-size="11.5" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">Ultrawide, longest_side</text><rect x="326.0" y="48.0" width="144.0" height="118.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="398.0" y="111.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">1</text><rect x="474.0" y="48.0" width="70.0" height="118.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="509.0" y="111.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">2</text><rect x="548.0" y="48.0" width="70.0" height="57.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="583.0" y="80.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">3</text><rect x="548.0" y="109.0" width="33.0" height="57.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="564.5" y="141.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">4</text><rect x="585.0" y="109.0" width="33.0" height="57.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="601.5" y="141.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">5</text><rect x="322.0" y="44.0" width="300.0" height="126.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="322.0" y="186.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">Each region cuts its longer side, so windows stay</text><text x="322.0" y="201.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">square-ish.</text><text x="10.0" y="221.0" font-size="11.5" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">16:10: both strategies agree</text><rect x="14.0" y="230.0" width="84.0" height="104.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="56.0" y="286.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">1</text><rect x="102.0" y="230.0" width="84.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="144.0" y="259.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">2</text><rect x="102.0" y="284.0" width="40.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="122.0" y="313.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">3</text><rect x="146.0" y="284.0" width="40.0" height="23.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="166.0" y="299.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">4</text><rect x="146.0" y="311.0" width="40.0" height="23.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="166.0" y="326.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">5</text><rect x="10.0" y="226.0" width="180.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="234.0" y="221.0" font-size="11.5" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">Portrait, longest_side</text><rect x="238.0" y="230.0" width="76.0" height="61.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="276.0" y="264.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">1</text><rect x="238.0" y="295.0" width="36.0" height="61.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="256.0" y="329.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">2</text><rect x="278.0" y="295.0" width="36.0" height="28.5" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="296.0" y="313.2" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">3</text><rect x="278.0" y="327.5" width="16.0" height="28.5" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="286.0" y="345.7" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">4</text><rect x="298.0" y="327.5" width="16.0" height="28.5" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="306.0" y="345.7" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">5</text><rect x="234.0" y="226.0" width="84.0" height="134.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="362.0" y="221.0" font-size="11.5" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">bsp.set_ratio_h(0.65), alternating</text><rect x="366.0" y="230.0" width="162.4" height="104.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="447.2" y="286.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">1</text><rect x="532.4" y="230.0" width="85.6" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="575.2" y="259.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">2</text><rect x="532.4" y="284.0" width="54.2" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="559.5" y="313.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">3</text><rect x="590.6" y="284.0" width="27.3" height="23.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="604.2" y="299.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">4</text><rect x="590.6" y="311.0" width="27.3" height="23.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="604.2" y="326.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">5</text><rect x="362.0" y="226.0" width="260.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="362.0" y="356.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">One ratio serves every side-by-side split;</text><text x="362.0" y="371.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">the stacked ones keep their own</text><text x="362.0" y="386.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">(bsp.set_ratio_v).</text><text x="362.0" y="407.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">No split has a ratio of its own.</text></svg>
</figure>

### bsp.set_ratio_h

**Expects:** a number between 0 and 1 (default 0.5).

**Does:** sets the first window's share of every **side-by-side**
BSP split. `resize("x", …)` nudges this value; the stacked splits
keep their own ratio (#56).

`resize("x", …)` moves one split instead and stores that split's
own ratio for the session (#3672); setting this value clears those
and applies to every side-by-side split again.

**Example:**

```lua
bsp.set_ratio_h(0.5)
```

### bsp.set_ratio_v

**Expects:** a number between 0 and 1 (default 0.5).

**Does:** sets the first window's share of every **stacked**
(top/bottom) BSP split. `resize("y", …)` nudges this value,
independently of the side-by-side ratio (#56).

`resize("y", …)` moves one split instead, as `bsp.set_ratio_h`
says, and setting this value clears the stacked splits' own ratios.

**Example:**

```lua
bsp.set_ratio_v(0.5)
```

### bsp.set_new_window_placement

**Expects:** `"first"`, `"last"`, `"before_focused"`, or
`"after_focused"`.

**Does:** sets where a new window enters the BSP order. Default
`"after_focused"`: the new window takes the split right after
the focused window, which keeps its frame; the windows after it
move one split deeper.

**Example:**

```lua
bsp.set_new_window_placement("after_focused")
```

### bsp.set_strategy_override

**Expects:**

- A space identifier.
- A strategy string.

**Does:** overrides the global BSP strategy for one space. Unset
spaces inherit the global value.

**Example:**

```lua
bsp.set_strategy_override("3", "alternating")
```

### bsp.set_ratio_h_override

**Expects:**

- A space identifier.
- A ratio number.

**Does:** overrides the global side-by-side BSP ratio for one
space.

**Example:**

```lua
bsp.set_ratio_h_override("3", 0.6)
```

### bsp.set_ratio_v_override

**Expects:**

- A space identifier.
- A ratio number.

**Does:** overrides the global stacked BSP ratio for one space.

**Example:**

```lua
bsp.set_ratio_v_override("3", 0.4)
```

### stack.set_master_count

**Expects:** a positive integer.

**Does:** sets how many windows are in the master zone.

**Example:**

```lua
stack.set_master_count(1)
```

### stack.set_master_ratio

**Expects:** a number between 0 and 1.

**Does:** sets the master zone's share of the split axis — the
width with a left/right stack zone, the height with a top/bottom
one (`stack.set_stack_position`). At layout time the *effective*
ratio is clamped so both zones keep `min_window_size` (#44) —
the stored value stays untouched and is honored again on a wider
screen; the cascade fallback only triggers when two min-size
zones cannot coexist at any ratio.

**Example:**

```lua
stack.set_master_ratio(0.6)
```

### stack.promote

**Expects:** nothing.

**Does:** moves the focused window to the master zone.

**Example:**

```lua
stack.promote()
```

### stack.demote

**Expects:** nothing.

**Does:** moves the focused window out of the master zone into the
stack.

**Example:**

```lua
stack.demote()
```

### stack.set_stack_position

**Expects:** `"top"`, `"right"` (default), `"bottom"`, or
`"left"`.

**Does:** sets which side of the space the stack zone takes;
the master zone gets the rest. `left`/`right` split the width,
`top`/`bottom` the height. The stack zone's orientation derives
from the position — a left/right zone stacks its windows vertically,
a top/bottom zone lines them up side by side; there is no
separate stack orientation knob. A pile always cascades
downward. When the stack leads (`left`/`top`) and the masters
line up along the split axis, the master zone fills from the
stack seam, so a promoted window appears beside the stack it
left.

**Example:**

```lua
stack.set_stack_position("bottom")
```

### stack.set_master_orientation

**Expects:** `"vertical"` or `"horizontal"` (default).

**Does:** sets how the master zone lines up its windows when
`master_count` is more than one: stacked top to bottom, or side
by side.

**Example:**

```lua
stack.set_master_orientation("vertical")
```

### stack.set_new_window_placement

**Expects:** `"first"`, `"last"`, `"before_focused"`, or
`"after_focused"`.

**Does:** sets where new windows enter the stack's order.
Default `"first"`: a new window becomes master.

**Example:**

```lua
stack.set_new_window_placement("last")
```

### stack.set_fill_when_alone

**Expects:** a boolean.

**Does:** `true` (the default): a single window takes the whole
usable area and starts sharing when a second window opens.
`false`: a lone window keeps the master zone it would have
beside a stack zone — the master ratio's share, on the master's
side of the split — and the stack zone stays empty; which
window holds that zone once a second opens is
`stack.set_new_window_placement`'s. On a screen too small to
hold two zones at `min_window_size` the lone window fills. Two
or more windows with no stack zone (every one a master) take
the whole area, so with a master count of two or more the kept
zone widens to the full area when the second window opens. The
Settings row is **If one window, fill the screen**; Scrolling's
counterpart is `scroll.set_fill_when_alone`.

**Example:**

```lua
stack.set_fill_when_alone(false)
```

### stack.set_master_count_override

**Expects:**

- A space identifier.
- A count number.

**Does:** overrides the global master count for one space.

**Example:**

```lua
stack.set_master_count_override("3", 2)
```

### stack.set_master_ratio_override

**Expects:**

- A space identifier.
- A ratio number.

**Does:** overrides the global master ratio for one space.

**Example:**

```lua
stack.set_master_ratio_override("3", 0.7)
```

### stack.set_stack_position_override

**Expects:**

- A space identifier.
- A position string (`"top"`, `"right"`, `"bottom"`, `"left"`).

**Does:** overrides the global stack position for one space.

**Example:**

```lua
stack.set_stack_position_override("3", "bottom")
```

### stack.toggle_stack_position

**Expects:** an optional space identifier; without one, the
focused space.

**Does:** moves that space's stack zone to the opposite side —
`"left"` ↔ `"right"`, `"top"` ↔ `"bottom"` — on the macOS Desktop
its screen shows now, and on no other Desktop. It starts from the
side the space draws there: its flip on that Desktop, else its
[override](#stackset_stack_position_override), else the
[global value](#stackset_stack_position). The flip lasts for the
session and is never a setting: Settings shows no row for it,
[`revert_settings`](cli.md#raw-ipc-protocol) leaves it, and
[`get_settings`](#get_settings) reports the authored side, while
[`get_state`](#get_state) reports the side drawn. A flip back
onto the authored side removes it. The master ratio and every
other size stay as they are. A screen showing a full-screen app
refuses the flip.

It survives a Desktop switch, a profile a Desktop binding loads, a
layout change and a sizing reset. It ends for every space on
`load_profile`, picking a built-in layout set, a config reload, any
Settings save, a backup restore or a change taken from a synced
folder, a reset, and
[`stack.set_stack_position`](#stackset_stack_position); for one
space, on every Desktop, it ends on
[`stack.set_stack_position_override`](#stackset_stack_position_override)
and when the space is deleted. A restart forgets it. To keep a side
per Desktop, bind a profile to that Desktop.

**Example:**

```lua
KiwiDesk.bind("hyper+f", function()
  stack.toggle_stack_position()
end)
```

### stack.set_master_orientation_override

**Expects:**

- A space identifier.
- An orientation string (`"vertical"`, `"horizontal"`).

**Does:** overrides the global master orientation for one space.

**Example:**

```lua
stack.set_master_orientation_override("3", "vertical")
```

### scroll.set_slot_size

**Expects:** a number (macOS points), `"NN%"` (a percentage),
or `0` (auto, default).

**Does:** sets the size of columns (horizontal) or rows
(vertical) in scrolling layouts. Auto is 95%, horizontal and
vertical alike.

Any resolved size is floored at Scrolling's minimum window size
([`set_min_window_size`](#set_min_window_size)) on the axis it
scrolls along — its width when it scrolls horizontally, its
height when it scrolls vertically — and capped at the axis
length.

A percentage is a share of the **pitch**, one window plus one
inner gap: `"50%"` is two windows, gaps included, `"33.33%"`
three. Points are absolute.

A row shorter than the axis keeps each slot at its size and
leaves the rest of the axis empty. A lone window fills the
available width or height unless its app refuses that size
([Accepted limitations](accepted-limitations.md)) or
`scroll.set_fill_when_alone` is off, when it keeps this slot
size. Accepted values: `%` clamps to 5–100%, points to ≥100.

:::unreleased
Under the anchor `follow` with `scroll.set_fill_when_alone` on, a row
shorter than the axis stretches its slots to fill the screen. The size
set here stays stored, and returns once the row no longer fits.
:::

**Example:**

```lua
scroll.set_slot_size(0)            -- auto
scroll.set_slot_size(400)          -- 400 pt
scroll.set_slot_size("50%")        -- two windows, gaps included
```

An interactive `resize` stops at both ends: it will not take
the slot below `min_window_size` (or an app's own learned
minimum), nor grow it past what fits on screen, nor past a
*maximum* the focused window's app enforces once KiwiDesk has
learned it (#1055). The app-maximum refusal bounces and pills;
the fits-on-screen stop stays wordless. The pill names the app
("This app won't go bigger", #1261); no setting caps a window's
maximum, and lowering `min_window_size` does not move it.

A size set *here* is not clamped: a slot wider than the screen
keeps that width and the layout draws what fits. A grow press
then does nothing; a shrink counts from what is *drawn*, not
from the stored number (#1057), and that resize rewrites the
stored value. When the focused window's app pins its size, a
press its bound blocks refuses in place with the pill and does
not resize the rest of the row.

### scroll.set_anchor

**Expects:** `"center"`, `"start"`, `"end"`, or `"follow"`.

**Does:** sets where the focused window rests in the viewport,
applied on *every* focus change.

- **`center`** — the focused window centers in the viewport.
- **`start`** / **`end`** — the focused window sits flush against
  the leading or trailing edge of the scroll axis. These are
  axis-relative: `start` is the left edge when scrolling
  horizontally, the top edge when vertical; `end` is the right or
  bottom edge. (The Settings picker shows the concrete edge —
  Left/Right or Top/Bottom — for the current orientation; the
  stored value stays axis-neutral.)
- **`follow`** (default) — the viewport holds its position and
  pans only the minimum needed to bring the focused window fully
  into view (Niri/PaperWM scroll-into-view). Moving focus up and
  down scroll symmetrically, an already-visible window does not
  move the viewport at all, and the side you came from stays open.

Focusing a *floating* window leaves the viewport where it is
under any anchor.

The three fixed anchors are **absolute**: the focused window
rests where the anchor says, whatever the row's extent, so under
`start` the windows before it in the row leave the screen on
that side, and a lone window kept at its slot
(`scroll.set_fill_when_alone`) leaves the rest of the screen
empty. Only `follow` keeps the row's extent on screen: a row
shorter than the axis sits flush at the leading edge under it.

:::unreleased
With `scroll.set_fill_when_alone` on, a row shorter than the axis fills
the screen under `follow` instead.
:::

`follow` remembers where the *focused window* rested, not how
far the row was pushed. One slot size serves every slot, so
resizing one (`resize`, `scroll.set_slot_size`, a mouse edge
drag) moves every window along the row, and the focused window
keeps its place on screen while the row rearranges around it;
the same holds when a window opens or closes ahead of the focus.
On a reorder — `swap`, a window dropped onto another, a drag on
the App Bar — the two windows trade places, and the view pans
only when the moved window's new slot would fall outside it.
Under `follow` the row never reveals empty margin past its
ends; near a row end the focus re-anchors only as far as it can.

A window resting flush against the **trailing** edge of the
viewport keeps that edge when the row rearranges around it, and
the space it gives up reveals more of the window behind it; a
window filling the whole viewport keeps its leading edge.

**Example:**

```lua
scroll.set_anchor("follow")
```

<figure>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 632 976" role="img" aria-label="scroll.set_anchor for each anchor with focus mid-row, on the first window and on the last. Follow is drawn as a before and after pair. Center still centres at the row ends, leaving the far side empty, and a screen beside it does not change that." font-family="-apple-system, system-ui, sans-serif"><text x="10.0" y="20.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">scroll.set_anchor (five windows A to E, slot "50%", heavy frame is the screen)</text><text x="10.0" y="60.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">center</text><text x="10.0" y="75.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">always centres</text><text x="467.0" y="47.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Focus mid-row (C)</text><rect x="320.0" y="57.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="344.0" y="85.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">A</text><rect x="566.0" y="57.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="590.0" y="85.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">E</text><rect x="372.0" y="57.0" width="42.5" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="393.2" y="86.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="418.5" y="57.0" width="97.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="467.0" y="86.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="519.5" y="57.0" width="42.5" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="540.8" y="86.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="368.0" y="53.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="157.0" y="135.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Focus on the first (A)</text><rect x="256.0" y="145.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="280.0" y="173.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">C D E</text><rect x="108.5" y="145.0" width="97.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="157.0" y="174.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="209.5" y="145.0" width="42.5" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="230.8" y="174.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><text x="83.2" y="173.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.6">empty</text><rect x="58.0" y="141.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="467.0" y="135.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Focus on the last (E)</text><rect x="320.0" y="145.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="344.0" y="173.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">A B C</text><rect x="372.0" y="145.0" width="42.5" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="393.2" y="174.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="418.5" y="145.0" width="97.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="467.0" y="174.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><text x="540.8" y="173.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.6">empty</text><rect x="368.0" y="141.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><line x1="10.0" y1="211.0" x2="622.0" y2="211.0" stroke="currentColor" stroke-opacity="0.25" stroke-width="1.2"/><text x="10.0" y="242.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">start</text><text x="10.0" y="257.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">flush left,</text><text x="10.0" y="272.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">whatever is there</text><text x="467.0" y="229.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Focus mid-row (C)</text><rect x="320.0" y="239.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="344.0" y="267.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">A B</text><rect x="566.0" y="239.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="590.0" y="267.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">E</text><rect x="372.0" y="239.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="418.5" y="268.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="469.0" y="239.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="515.5" y="268.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="368.0" y="235.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="157.0" y="317.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Focus on the first (A)</text><rect x="256.0" y="327.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="280.0" y="355.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">C D E</text><rect x="62.0" y="327.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="108.5" y="356.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="159.0" y="327.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="205.5" y="356.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="58.0" y="323.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="467.0" y="317.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Focus on the last (E)</text><rect x="320.0" y="327.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="344.0" y="355.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">A–D</text><rect x="372.0" y="327.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="418.5" y="356.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><text x="515.5" y="355.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.6">empty</text><rect x="368.0" y="323.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><line x1="10.0" y1="393.0" x2="622.0" y2="393.0" stroke="currentColor" stroke-opacity="0.25" stroke-width="1.2"/><text x="10.0" y="424.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">end</text><text x="10.0" y="439.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">flush right,</text><text x="10.0" y="454.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">whatever is there</text><text x="467.0" y="411.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Focus mid-row (C)</text><rect x="320.0" y="421.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="344.0" y="449.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">A</text><rect x="566.0" y="421.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="590.0" y="449.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">D E</text><rect x="372.0" y="421.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="418.5" y="450.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="469.0" y="421.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="515.5" y="450.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="368.0" y="417.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="157.0" y="499.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Focus on the first (A)</text><rect x="256.0" y="509.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="280.0" y="537.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">B–E</text><rect x="159.0" y="509.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="205.5" y="538.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><text x="108.5" y="537.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.6">empty</text><rect x="58.0" y="505.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="467.0" y="499.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Focus on the last (E)</text><rect x="320.0" y="509.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="344.0" y="537.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">A B C</text><rect x="372.0" y="509.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="418.5" y="538.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="469.0" y="509.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="515.5" y="538.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><rect x="368.0" y="505.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><line x1="10.0" y1="575.0" x2="622.0" y2="575.0" stroke="currentColor" stroke-opacity="0.25" stroke-width="1.2"/><text x="10.0" y="606.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">follow</text><text x="10.0" y="621.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">(default)</text><text x="10.0" y="636.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">before and after</text><text x="467.0" y="593.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Before: focus on B</text><rect x="566.0" y="603.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="590.0" y="631.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">C D E</text><rect x="372.0" y="603.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="418.5" y="632.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="469.0" y="603.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="515.5" y="632.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="368.0" y="599.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="157.0" y="681.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">After: focus on C, pans one slot</text><rect x="10.0" y="691.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="34.0" y="719.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">A</text><rect x="256.0" y="691.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="280.0" y="719.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">D E</text><rect x="62.0" y="691.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="108.5" y="720.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="159.0" y="691.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="205.5" y="720.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="58.0" y="687.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="467.0" y="681.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Back on B: nothing moves</text><rect x="320.0" y="691.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="344.0" y="719.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">A</text><rect x="566.0" y="691.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="590.0" y="719.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">D E</text><rect x="372.0" y="691.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="418.5" y="720.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="469.0" y="691.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="515.5" y="720.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="368.0" y="687.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><line x1="10.0" y1="757.0" x2="622.0" y2="757.0" stroke="currentColor" stroke-opacity="0.25" stroke-width="1.2"/><text x="10.0" y="788.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">follow at the ends</text><text x="10.0" y="803.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">never shows empty</text><text x="10.0" y="818.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">margin past the row</text><text x="467.0" y="775.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Focus on the first (A)</text><rect x="566.0" y="785.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="590.0" y="813.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">C D E</text><rect x="372.0" y="785.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="418.5" y="814.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="469.0" y="785.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="515.5" y="814.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="368.0" y="781.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="467.0" y="863.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95" font-weight="600">Focus on the last (E)</text><rect x="320.0" y="873.0" width="48.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="344.0" y="901.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">A B C</text><rect x="372.0" y="873.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="418.5" y="902.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="469.0" y="873.0" width="93.0" height="50.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="515.5" y="902.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><rect x="368.0" y="869.0" width="198.0" height="58.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="10.0" y="944.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">Center keeps the focus in the middle even on the first or last window: the far side stays empty. A</text><text x="10.0" y="959.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">screen beside it does not change that. Dashed stubs hang past the edge of the screen.</text></svg>
</figure>

### scroll.set_orientation

**Expects:** `"horizontal"` or `"vertical"`.

**Does:** sets the scroll direction. Horizontal: columns scroll
left/right. Vertical: rows scroll up/down.

Vertical rows overflow only at the bottom: a row scrolled past
the top stays pinned at the border with its upper strip peeking
behind the focused row
([Blocked by macOS (SIP)](design-decisions.md#blocked-by-macos-sip)).
On an edge with no screen beyond it, a slot scrolled far
offscreen keeps a small fixed sliver visible. An edge with
another screen beyond it is a wall: a scrolled-out slot stops
flush at the border, fully on its own screen, stacked behind
the visible ones, never resized and never rendered on the
neighbor screen. Which edges are walls follows your screen
arrangement, updated as a screen is plugged in or out.

**Example:**

```lua
scroll.set_orientation("horizontal")
```

<figure>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 632 512" role="img" aria-label="Scrolling at a screen edge. With nothing beside it, off-screen slots hang past the edge. With a screen beside it, that edge is a wall: off-screen slots stop flush and stack behind what shows, and the neighbouring screen keeps its own windows." font-family="-apple-system, system-ui, sans-serif"><defs><pattern id="kd-v3-edge-hatch" width="4" height="4" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><line x1="0" y1="0" x2="0" y2="4" stroke="var(--sl-color-red, #e5484d)" stroke-width="1.2"/></pattern></defs><text x="10.0" y="22.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">Scrolling at a screen edge (six windows A to F, slot &quot;50%&quot;, focus on C)</text><rect x="11.6" y="62.0" width="88.4" height="104.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="55.8" y="118.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">A B</text><rect x="300.0" y="62.0" width="88.4" height="104.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="344.2" y="118.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">E F</text><rect x="104.0" y="62.0" width="94.0" height="104.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="151.0" y="118.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="202.0" y="62.0" width="94.0" height="104.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="249.0" y="118.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="100.0" y="58.0" width="200.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><rect x="302.0" y="214.0" width="84.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.45" stroke-width="1.2"/><rect x="305.0" y="218.0" width="37.0" height="104.0" rx="3" fill="currentColor" fill-opacity="0.07" stroke="currentColor" stroke-opacity="0.4" stroke-width="1.2"/><text x="323.5" y="274.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">X</text><rect x="346.0" y="218.0" width="37.0" height="104.0" rx="3" fill="currentColor" fill-opacity="0.07" stroke="currentColor" stroke-opacity="0.4" stroke-width="1.2"/><text x="364.5" y="274.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">Y</text><text x="344.0" y="340.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.8">its own Space</text><rect x="305.0" y="280.0" width="78.0" height="38.0" rx="2" fill="var(--sl-color-red, #e5484d)" fill-opacity="0.15" stroke="var(--sl-color-red, #e5484d)" stroke-opacity="1" stroke-width="1.2"/><rect x="305.0" y="280.0" width="78" height="38" fill="url(#kd-v3-edge-hatch)"/><path d="M338 293 L350 305 M350 293 L338 305" stroke="var(--sl-color-red, #e5484d)" stroke-width="2" stroke-linecap="round"/><text x="344.0" y="210.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1" font-weight="600">E never here</text><rect x="11.6" y="220.0" width="88.4" height="104.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.6" stroke-width="1.2" stroke-dasharray="4 3"/><text x="55.8" y="276.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.9">A B</text><rect x="203.0" y="216.0" width="96.0" height="14" rx="2" fill="none" stroke="currentColor" stroke-opacity=".65" stroke-width="1.1" stroke-dasharray="4 3"/><rect x="203.0" y="220.0" width="96.0" height="14" rx="2" fill="none" stroke="currentColor" stroke-opacity=".65" stroke-width="1.1" stroke-dasharray="4 3"/><rect x="100.0" y="224.0" width="98.0" height="98.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="149.0" y="277.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="202.0" y="224.0" width="98.0" height="98.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="251.0" y="277.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="100.0" y="214.0" width="200.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="251.0" y="210.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95">E F behind D</text><rect x="14.0" y="376.0" width="84.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.45" stroke-width="1.2"/><rect x="17.0" y="380.0" width="37.0" height="104.0" rx="3" fill="currentColor" fill-opacity="0.07" stroke="currentColor" stroke-opacity="0.4" stroke-width="1.2"/><text x="35.5" y="436.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">P</text><rect x="58.0" y="380.0" width="37.0" height="104.0" rx="3" fill="currentColor" fill-opacity="0.07" stroke="currentColor" stroke-opacity="0.4" stroke-width="1.2"/><text x="76.5" y="436.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">Q</text><text x="56.0" y="502.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.8">its own Space</text><rect x="302.0" y="376.0" width="84.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0.03" stroke="currentColor" stroke-opacity="0.45" stroke-width="1.2"/><rect x="305.0" y="380.0" width="37.0" height="104.0" rx="3" fill="currentColor" fill-opacity="0.07" stroke="currentColor" stroke-opacity="0.4" stroke-width="1.2"/><text x="323.5" y="436.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">X</text><rect x="346.0" y="380.0" width="37.0" height="104.0" rx="3" fill="currentColor" fill-opacity="0.07" stroke="currentColor" stroke-opacity="0.4" stroke-width="1.2"/><text x="364.5" y="436.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">Y</text><text x="344.0" y="502.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.8">its own Space</text><rect x="101.0" y="378.0" width="49.0" height="14" rx="2" fill="none" stroke="currentColor" stroke-opacity=".65" stroke-width="1.1" stroke-dasharray="4 3"/><rect x="101.0" y="382.0" width="49.0" height="14" rx="2" fill="none" stroke="currentColor" stroke-opacity=".65" stroke-width="1.1" stroke-dasharray="4 3"/><rect x="250.0" y="378.0" width="49.0" height="14" rx="2" fill="none" stroke="currentColor" stroke-opacity=".65" stroke-width="1.1" stroke-dasharray="4 3"/><rect x="250.0" y="382.0" width="49.0" height="14" rx="2" fill="none" stroke="currentColor" stroke-opacity=".65" stroke-width="1.1" stroke-dasharray="4 3"/><rect x="100.0" y="386.0" width="51.0" height="98.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="125.5" y="439.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="151.0" y="386.0" width="98.0" height="98.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="200.0" y="439.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="249.0" y="386.0" width="51.0" height="98.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="274.5" y="439.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="100.0" y="376.0" width="200.0" height="112.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><text x="125.5" y="372.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95">A behind B</text><text x="274.5" y="372.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="0.95">E F behind D</text><text x="396.0" y="72.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">Nothing beside it: both edges open</text><text x="396.0" y="87.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">Off-screen slots hang past the edge. A</text><text x="396.0" y="102.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">small sliver of each stays on screen,</text><text x="396.0" y="117.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">here behind C and D.</text><text x="396.0" y="228.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">A screen on the right: that edge is a</text><text x="396.0" y="243.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">wall</text><text x="396.0" y="258.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">Far slots stop flush, whole, never</text><text x="396.0" y="273.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">resized and never on the neighbour,</text><text x="396.0" y="288.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">which keeps its own windows. The left</text><text x="396.0" y="303.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">edge stays open.</text><text x="396.0" y="390.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">Screens on both sides, focus centred</text><text x="396.0" y="405.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">B and D would cross the walls, so they</text><text x="396.0" y="420.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">stop flush and tuck under C. A sits</text><text x="396.0" y="435.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">behind B, E and F behind D. Each side</text><text x="396.0" y="450.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">keeps its own stack. Dashed steps:</text><text x="396.0" y="465.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">stacked in the same frame, drawn apart.</text></svg>
</figure>

### scroll.set_new_window_placement

**Expects:** `"first"`, `"last"`, `"before_focused"`, or
`"after_focused"`.

**Does:** sets where new windows land. Default
`"after_focused"`.

**Example:**

```lua
scroll.set_new_window_placement("after_focused")
```

### scroll.set_fill_when_alone

**Expects:** a boolean (default `true`).

**Does:** `true`: a single window in a scrolling space takes
the whole width or height and starts sharing when a second
window opens. `false`: a lone window keeps the slot size
(`scroll.set_slot_size`) it would have beside a neighbour, and
the rest of the axis stays empty; where along the axis it rests
is `scroll.set_anchor`'s. Stack has the same toggle
(`stack.set_fill_when_alone`).

:::unreleased
The Settings row is **Fill the screen when there's room**. What counts
is the single column or row, however many windows share it. Under the
`follow` anchor, `true` also stretches several columns or rows evenly
while the row leaves room on the screen. A stretched row keeps its
stored slot size, and a shrink along it is refused with a pill.
:::

**Example:**

```lua
scroll.set_fill_when_alone(false)
```

### scroll.set_shared_tracks

:::unreleased
**Expects:** a boolean (default `true`).

**Does:** sets whether several windows can share a column, or a row
where the space scrolls up and down. Windows in one column split its
height; `resize` across the scroll direction divides it, and the ones
that do not fit wait behind a "+n"
([When windows no longer fit](#when-windows-no-longer-fit)). `false`:
every window gets a column of its own, in the same order, and
`move_to_track` is refused with a pill. Turning it on again does not bring
the shared columns back. A layout change ends them too, including the one
`reload_config` makes.

**Example:**

```lua
scroll.set_shared_tracks(false)
```
:::

### scroll.set_new_window

:::unreleased
**Expects:** `"own_track"` (default) or `"focused_track"`.

**Does:** sets whether a new window opens in a column of its own or in
the focused one; rows where the space scrolls up and down.
[`scroll.set_new_window_placement`](#scrollset_new_window_placement)
says where: among the columns, or among the windows of the focused
column. Where the column is full the new window shows and another waits
behind the "+n". Without effect while
[`scroll.set_shared_tracks`](#scrollset_shared_tracks) is off.

**Example:**

```lua
scroll.set_new_window("focused_track")
```
:::

### scroll.set_slot_size_override

**Expects:**

- A space identifier.
- A slot size in macOS points (same shape as
  `scroll.set_slot_size`).

**Does:** overrides the global slot size for one space. In the
GUI: the space's **Customize** override editor, slot-size
**Override** box (unchecked inherits the Layout Defaults value).

**Example:**

```lua
scroll.set_slot_size_override("3", 400)   -- 400 pt in space "3"
```

### scroll.set_shared_tracks_override

:::unreleased
**Expects:**

- A space identifier.
- A boolean.

**Does:** overrides [`scroll.set_shared_tracks`](#scrollset_shared_tracks)
for one space.

**Example:**

```lua
scroll.set_shared_tracks_override("3", false)
```
:::

### scroll.set_new_window_override

:::unreleased
**Expects:**

- A space identifier.
- `"own_track"` or `"focused_track"`.

**Does:** overrides [`scroll.set_new_window`](#scrollset_new_window) for
one space.

**Example:**

```lua
scroll.set_new_window_override("3", "focused_track")
```
:::

### scroll.set_anchor_override

**Expects:**

- A space identifier.
- An anchor string.

**Does:** overrides the global anchor for one space.

**Example:**

```lua
scroll.set_anchor_override("3", "center")
```

### scroll.set_orientation_override

**Expects:**

- A space identifier.
- An orientation string.

**Does:** overrides the global orientation for one space.

**Example:**

```lua
scroll.set_orientation_override("3", "vertical")
```

### grid.set_type

**Expects:** `"dynamic"` or `"rigid"`.

**Does:** sets the grid layout type.

**Example:**

```lua
grid.set_type("dynamic")
```

### grid.set_fill_empty_cells

**Expects:** `true` or `false`.

**Does:** if true, resizes windows to fill empty cells.

**Example:**

```lua
grid.set_fill_empty_cells(true)
```

### grid.set_split_direction

**Expects:** `"horizontal"` or `"vertical"`.

**Does:** sets the grid fill order for both grid types (#217):
`horizontal` (Columns first) fills across a row then wraps down;
`vertical` (Rows first) fills down a column then wraps across. For
a dynamic grid it also sets which way the grid grows.

**Example:**

```lua
grid.set_split_direction("horizontal")
```

### grid.set_dimensions

**Expects:** two positive integers (columns, rows).

**Does:** sets the grid's columns and rows: a rigid grid lays
these, and a dynamic grid balances up to them.

The columns and rows are a limit: where a cell would fall under
the grid's [minimum window size](#set_min_window_size), the grid
lays as many as fit, as
[auto-size](#gridset_auto_size) does, and the windows past its
cells scroll through its last track
([When windows no longer fit](#when-windows-no-longer-fit)).

**Example:**

```lua
grid.set_dimensions(3, 2)
```

### grid.set_auto_size

**Expects:** `true` or `false` (default `false`).

**Does:** when true, derives the grid's dimensions from the
screen over the typed `columns`/`rows`. It caps a dynamic grid
and fixes a rigid one alike. Windows past the resulting
capacity overflow as
[When windows no longer fit](#when-windows-no-longer-fit)
describes.

The grid takes as many columns as fit at Grid's minimum window
width and as many rows as fit at its minimum height
([`set_min_window_size`](#set_min_window_size)):
`floor(usable width / (min width + horizontal inner gap))`
columns and `floor(usable height / (min height + vertical inner
gap))` rows, at least 1 each.

**Example:**

```lua
grid.set_auto_size(true)
```

### grid.set_column_weight

**Expects:**

- A column number, counting from 1 at the left.
- A positive number: that column's share of the width, `1` being
  an equal share.

**Does:** sets one column's width relative to the others (#763).
`grid.set_column_weight(1, 2)` in a three-column grid makes the
first column twice as wide as each of the other two. A column
with no weight set takes `1`, so a column the grid adds later
takes an ordinary share.

The weights belong to **positions, not windows**, like a
spreadsheet's column widths: a grid fills in arrangement order,
so when a window closes the windows after it move forward into
columns that keep their sizes. A grid that shows fewer columns
than you have weights for — a dynamic grid with fewer windows,
an auto-size grid on a smaller screen — uses the first ones and
keeps the rest for when the columns come back. With
[`fill_empty_cells`](#gridset_fill_empty_cells) on, the last
window of a short row spans the columns left in its row, so the
columns stay lined up in every row.

A column is never drawn narrower than the grid's minimum window
width ([`set_min_window_size`](#set_min_window_size)), or the
minimum its app enforces: it takes the room from the other
columns by their weights. `resize` and mouse resizes write a
session layer over this value, which this setter clears on every
space.

**Example:**

```lua
grid.set_column_weight(1, 2)
```

### grid.set_row_weight

**Expects:**

- A row number, counting from 1 at the top.
- A positive number: that row's share of the height.

**Does:** the row twin of
[`grid.set_column_weight`](#gridset_column_weight).

**Example:**

```lua
grid.set_row_weight(1, 1.5)
```

### grid.set_new_window_placement

**Expects:** `"first"`, `"last"`, `"before_focused"`, or
`"after_focused"`.

**Does:** sets where a new window enters the grid order. Default
`"last"`: appending keeps the existing cells in place.

**Example:**

```lua
grid.set_new_window_placement("last")
```

### grid.set_type_override

**Expects:**

- A space identifier.
- A type string.

**Does:** overrides the global grid type for one space.

**Example:**

```lua
grid.set_type_override("3", "rigid")
```

### grid.set_fill_empty_cells_override

**Expects:**

- A space identifier.
- A boolean.

**Does:** overrides the global fill behavior for one space.

**Example:**

```lua
grid.set_fill_empty_cells_override("3", false)
```

### grid.set_split_direction_override

**Expects:**

- A space identifier.
- A direction string.

**Does:** overrides the global split direction for one space.

**Example:**

```lua
grid.set_split_direction_override("3", "vertical")
```

### grid.set_dimensions_override

**Expects:**

- A space identifier.
- Two integers (columns, rows).

**Does:** overrides the global dimensions for one space.

**Example:**

```lua
grid.set_dimensions_override("3", 4, 3)
```

### grid.set_auto_size_override

**Expects:**

- A space identifier.
- A boolean.

**Does:** overrides the global auto-size flag for one space.

**Example:**

```lua
grid.set_auto_size_override("3", true)
```

### grid.set_column_weight_override

**Expects:**

- A space identifier.
- A column number, counting from 1.
- A positive weight.

**Does:** sets one column's weight for one space, starting from
the weights that space had, and clears that space's resize
session layer for the columns.

**Example:**

```lua
grid.set_column_weight_override("3", 2, 1.5)
```

### grid.set_row_weight_override

**Expects:**

- A space identifier.
- A row number, counting from 1.
- A positive weight.

**Does:** the row twin of
[`grid.set_column_weight_override`](#gridset_column_weight_override).

**Example:**

```lua
grid.set_row_weight_override("3", 1, 2)
```

### monocle.set_orientation

**Expects:** `"horizontal"` or `"vertical"`.

**Does:** sets the focus axis. Horizontal: `focus("left"/"right")`
cycles through windows. Vertical: `focus("up"/"down")` cycles.

**Example:**

```lua
monocle.set_orientation("horizontal")
```

### monocle.set_orientation_override

**Expects:**

- A space identifier.
- An orientation string.

**Does:** overrides the global orientation for one space.

**Example:**

```lua
monocle.set_orientation_override("3", "vertical")
```

### monocle.set_hide_style

**Expects:** `"stack"` or `"park"` (default `"stack"`).

**Does:** sets how the unfocused monocle windows are hidden.
`"stack"` keeps them all at the full monocle frame behind the
focused one. `"park"` moves them to the corner of the screen
the space stash uses (a ~1 pt sliver stays visible per parked
window), and the focus switch snaps without animating.

Pick `"park"` when the stack shows through a window with a
transparent or blurred background, or through the side gaps
around a window that cannot fill the monocle frame
([Accepted limitations](accepted-limitations.md) on
app-enforced sizes). Mission Control shows the parked windows
at the corner.

**Example:**

```lua
monocle.set_hide_style("park")
```

### monocle.set_maximize_windows

**Expects:** `true` or `false` (default `false`). Settings ▸
Layout Defaults ▸ Monocle ▸ Maximize windows.

**Does:** on every Monocle Space, every window fills the screen's
visible frame with no gaps, parked windows included. Both bars read
as Hidden in Monocle, so `space_bar.toggle_reveal()` and
`app_bar.toggle_reveal()` still show a bar over the window.

Under [`kiwishelf.set_menu_bar_icon`](#kiwishelfset_menu_bar_icon)'s
default, `"auto"`, the menu-bar item names the Space.

The pocket rests there as its handle while
[`kiwishelf.set_maximized_visibility`](#kiwishelfset_maximized_visibility)
is `"auto"`, and otherwise shows only during a window drag or while a
window goes in or out.

The focus border and the marks step aside on the tiled windows.
`toggle_maximized` works as on any layout. Moving the pointer to a
bar's screen edge brings it in as
[`kiwishelf.set_maximized_visibility`](#kiwishelfset_maximized_visibility)
says.

**Example:**

```lua
monocle.set_maximize_windows(true)
```

### monocle.set_new_window_placement

**Expects:** `"first"`, `"last"`, `"before_focused"`, or
`"after_focused"`.

**Does:** sets where a new window lands in the monocle cycle,
which is also its place in the focus order. Default `"first"`:
a new window comes to the front of the carousel.

**Example:**

```lua
monocle.set_new_window_placement("first")
```

### track.swap

**Expects:** `"prev"` or `"next"` (the
[`move_to_track`](#move_to_track) sequence vocabulary — see
its table for what prev/next means per axis: left/right for
columns, above/below for rows).

**Does:** swaps the focused window's **entire track** — its
windows, sizes and in-track shares — with the adjacent track in
the sequence; the window-level `swap` stays spatial. Never
wraps; refused when the space is not in track mode, no tiled
window is focused, or no track lies that way. Also refused when
the swap would touch the **overflow track** while it is folding
two or more tracks together — under a fixed limit
(`track.set_limit` with automatic tracks off) or on a screen
too narrow to fit the tracks at `min_window_size`; raise the
limit or widen the screen to reorder the overflow.

:::unreleased
Scrolling spaces accept this verb too. There it swaps the focused
window's whole column, or row where the space scrolls up and down.
:::

**Example:**

```lua
track.swap("next")
```

### track.set_axis

**Expects:** `"vertical"` (default) or `"horizontal"`.

**Does:** sets which way tracks run. Vertical tracks are
columns side by side (windows stack top-to-bottom inside one);
horizontal tracks are rows. The axis also decides which
`resize` axis trades track space and which pair of directions
`move_to_track` accepts.

**Example:**

```lua
track.set_axis("vertical")
```

### track.set_limit

**Expects:** `0`, or an integer ≥ 2 (default `3`).

**Does:** sets how many tracks a space shows, the **overflow
track** counted. `0` restores the **automatic** track limit
(`track.set_auto_tracks`); a positive value pins the limit and
turns automatic off. The last track is the overflow track at
the far edge, which collects the surplus (#192): a new
`own_track` window past the normal tracks opens it, and further
windows fold into it.
`move_to_track` can open the overflow track but not go past it.
A screen that cannot fit the tracks at `min_window_size` shows
fewer at render time. The last positive value is remembered and
restored when automatic is turned off again. A limit of 1 is
refused (#1354).

**Example:**

```lua
track.set_limit(3)
```

### track.set_auto_tracks

**Expects:** `true` or `false` (default `true`).

**Does:** whether the track limit is managed automatically. On,
tracks open and collapse as windows come and go, with no cap;
off pins the cap to `track.set_limit`'s value.

The track twin of `grid.set_auto_size`. `track.set_limit(0)`
turns this on; `track.set_limit(n)` turns it off with a cap of
`n`.

**Example:**

```lua
track.set_auto_tracks(false)
```

### track.set_new_window

**Expects:** `"focused_track"` (default) or `"own_track"`.

**Does:** decides where a new window lands in a track space.

- `focused_track` (**fill-then-spill**, the default): the window
  **joins** the focused window's track, placed among its windows
  by [`track.set_new_window_position`](#trackset_new_window_position),
  until that track cannot fit another window at
  `min_window_size`, when it **spills into a new track** beside
  the focused one. Focus follows the new window. With no room
  for another track under a fixed
  [`track.set_limit`](#trackset_limit) cap, or for a window
  `move_to_space` drops onto a full track, it joins the
  focused track
  ([When windows no longer fit](#when-windows-no-longer-fit)).
- `own_track`: each new window opens its **own** new track,
  positioned among the others by
  [`track.set_new_window_position`](#trackset_new_window_position).
  Falls back to joining once `track.set_limit` is reached.

The fill-then-spill boundary is how many windows fit at
`min_window_size`, so a smaller screen spills sooner.

**Example:**

```lua
track.set_new_window("own_track")
```

### track.set_new_window_position

**Expects:** `"first"` (default), `"last"`, `"before_focused"`,
or `"after_focused"`.

**Does:** places the new window within the
[`track.set_new_window`](#trackset_new_window) choice. For
`own_track` it positions the **new track** among the others
(`first` = leftmost column / topmost row, `last` = the far edge,
`before`/`after_focused` = beside the focused track). For
`focused_track` it positions the window among that **track's
windows** (`first`/`last` = the track's ends,
`before`/`after_focused` = around the focused window). Default
`first`: a new window lands at the visible front.

**Example:**

```lua
track.set_new_window_position("after_focused")
```

### track.set_axis_override

**Expects:**

- A space identifier.
- An axis string.

**Does:** overrides the global axis for one space.

**Example:**

```lua
track.set_axis_override("code", "horizontal")
```

### track.set_limit_override

**Expects:**

- A space identifier.
- `0`, or an integer ≥ 2.

The overflow track is counted, as in `track.set_limit`, and 1 is
refused.

**Does:** overrides the global track cap for one space. Like the
global setter, a positive value also turns automatic off for that
space, and `0` turns it back on.

**Example:**

```lua
track.set_limit_override("code", 2)
```

### track.set_auto_tracks_override

**Expects:**

- A space identifier.
- A boolean.

**Does:** overrides the auto-track-limit flag for one space.

**Example:**

```lua
track.set_auto_tracks_override("code", false)
```

## KiwiShelf

**KiwiShelf** is where both bars are managed — the
[App Bar](#app-bar) and the [Space Bar](#space-bar), on one edge
or each on its own.
`kiwishelf.set_*` sets how deep the shelf is, where the bars sit
along their edge, how the two share one, and the styling, colours and app glyph style they share;
each bar keeps its own content and the shape of its active
indicator. Stored as `settings.kiwishelf` in a profile.

The shelf reserves its edge in a layout where a bar draws at
rest ([`space_bar.set_visibility`](#space_barset_visibility)):
in every layout while the Space Bar does, and otherwise only in
the layouts whose App Bar does (monocle and scrolling show one
by default). Where the Space Bar draws nothing at rest,
switching a Space between a layout that shows an App Bar and one
that does not moves its windows by the strip.

A bar can also show without reserving:
[`space_bar.set_reserve`](#space_barset_reserve) and
[`app_bar.set_reserve`](#app_barset_reserve) draw it over the windows instead, and an edge
stays reserved while either bar on it reserves.

Both bars hide on a screen showing a native-fullscreen app and
return with the Desktop.

They also hide on a screen whose front window — one KiwiDesk
manages — fills that whole screen, such as a slide show or a
borderless-fullscreen game or player, and return when another
window comes in front or that window stops filling the screen.
KiwiDesk leaves such a window where its app put it and never
moves it clear of the bars.

Each bar sets its own edge —
[`space_bar.set_edge`](#space_barset_edge) and
[`app_bar.set_edge`](#app_barset_edge). On the same edge the two
share one shelf, as described here; on different edges each bar
is its own, with its own plate, and `set_order`, `set_minimum` and
the divider do nothing until they share an edge again. Everything
else on this page applies to both bars wherever they sit, and
`set_alignment` places each bar along its own edge. Each edge is
reserved where its bar draws at rest: the Space Bar's in every
layout, the App Bar's only in the layouts where it does — so with
the bars split, switching a Space into or out of such a layout
moves its windows by the App Bar's strip. Where the two edges
meet at a corner, the Space Bar runs the whole edge and the App
Bar stops at it.

A bar's edge may also differ per screen — `set_edge`'s optional
screen argument — and each screen reserves the edges its own
bars sit on, so the bars may share one shelf on one screen and
sit apart on another.

An edge whose every bar has `reserve` off is not reserved
([`space_bar.set_reserve`](#space_barset_reserve)): its bar
draws over the windows.

While both bars show they are one plate with two sections, in
the order `set_order` gives them, placed along the edge as one
run by `set_alignment`, `set_item_gap` apart with a thin divider
between them. Each section is as long as its items need while
both fit. When they need more than the edge holds, the Space Bar
shrinks, never below its [minimum](#kiwishelfset_minimum), and
the App Bar takes the rest.

A section whose items overflow fades its content on each side
that cuts an item, with a count of the items not wholly shown
there; click the count to page, and a side at its end shows
nothing. The mouse wheel (either axis, tilt or shift-wheel) and
the trackpad scroll a section along the edge, natural scrolling
respected; a scroll or a page holds until the active Space or
the focus changes. While the shelf is full, drag the divider to
change the Space Bar minimum, as `set_minimum` does, and
double-click it to restore the default.

### kiwishelf.set_alignment

**Expects:** `"start"`, `"center"`, or `"end"`
(default `"center"`).

**Does:** places the shelf's run along the edge — a lone bar, or
both bars as one run, an `"auto"` bar's handle counting as its bar
there. Values are edge-relative: a left edge's
`start` is its top, a top edge's `start` its left. Once the run
overflows, all three values behave the same.

When an App Bar section appears or leaves, the run grows or
shrinks, so the Space Bar moves unless the alignment anchors the
run at the Space Bar's end: `start` under `spaces_first`, `end`
under `apps_first`.

**Example:**

```lua
kiwishelf.set_alignment("start")
```

### kiwishelf.set_order

**Expects:** `"spaces_first"` or `"apps_first"` (default
`"spaces_first"`).

**Does:** sets which bar's section comes first in the run while
both show. Edge-relative, like `set_alignment`.

**Example:**

```lua
kiwishelf.set_order("apps_first")
```

### kiwishelf.set_minimum

**Expects:** a percentage of the edge, 20–80 (default `30`);
values outside the range are clamped.

**Does:** sets how much of the edge the Space Bar keeps once both
bars together need more than the edge holds: the Space Bar
shrinks to it and no further, and the App Bar scrolls instead.
A floor on shrinking, never a length the Space Bar is padded up
to — a Space Bar needing less keeps its own length and the App
Bar gets the rest. Whatever the minimum, the Space Bar keeps its
active Space and a fade each side in view.

**Example:**

```lua
kiwishelf.set_minimum(40)
```

### kiwishelf.set_thickness

**Expects:** thickness in points (default `40`; anything below
`20` is raised to it).

**Does:** sets the shelf's thickness — both bars' — carved out of
the layout.

The starter setup seeds `32` when the main screen is shorter than
1000 pt.

**Example:**

```lua
kiwishelf.set_thickness(32)
```

### kiwishelf.set_glyph_size

**Expects:** points; `0` (default) means auto. A negative value
is raised to `0`.

**Does:** sets how large both bars' content draws across the
shelf — app icons and glyphs, Space identifiers and counts. `0`
fills the thickness. A positive value draws that size and leaves
the rest of the thickness as room around each item; the thickness
stays what the shelf reserves, and item boxes and plates keep it.
The content never draws thinner than a `20` pt shelf's nor
thicker than the shelf, and the stored value is kept, so a thicker
shelf later brings back a larger size. An automatic
[`font_size`](#kiwishelfset_font_size) follows it. Automatic
equals the thickness, so `thickness − 2 × room` leaves that room
on each side: `28` on a `40` pt shelf leaves `6` pt.

**Example:**

```lua
kiwishelf.set_glyph_size(16)
```

### kiwishelf.set_outer_margin

**Expects:** points (default `0`; a negative value is raised to
it).

**Does:** sets the shelf's distance from the screen border; `0`
is flush. From the border inwards: outer margin, the strip, inner
margin, then the windows' own outer gap.

Above `0`, the bar keeps at least the outer margin from the
screen's sides at both ends of its edge too, whatever its
background, so it never touches them. At `0` a `full` plate runs
edge to edge.

**Example:**

```lua
kiwishelf.set_outer_margin(10)
```

### kiwishelf.set_inner_margin

**Expects:** points (default `0`; a negative value is raised to
it).

**Does:** adds room on the shelf's window side, on top of the
windows' outer gap. The outer gap alone keeps the focus ring's
clearance, so `0` means the gap governs.

**Example:**

```lua
kiwishelf.set_inner_margin(4)
```

### kiwishelf.set_background_style

**Expects:** `"boxed"` or `"plain"` (default `"plain"`).

**Does:** sets WHERE the background is drawn, for both bars:
- **boxed** — a box per item honoring the corner roundness
  (0% = square, 100% = full capsule).
- **plain** — no per-item box; the items sit on a shared
  translucent plate, whose reach is `set_background_fit`.

Liquid Glass is a separate finish toggle, `set_liquid_glass`
(below), that lays over either style.

**Example:**

```lua
kiwishelf.set_background_style("plain")
```

### kiwishelf.set_liquid_glass

**Expects:** a boolean (default `true`).

**Does:** lays a macOS 26 Liquid Glass material over both bars'
item backgrounds (the boxes or the plate); it combines with
either shape. The shelf's
[`fill_color`](#kiwishelf-colours) tints the glass: a colored
layer sits behind the glass and the glass refracts it, strongest
at the shelf's screen edge and fading to an eighth of that
strength toward your windows.
The material's light or dark variant follows the fill too: a
dark `fill_color` pins the dark glass. A light `fill_color` pins
nothing — only the dark variant can be pinned — and the glass
follows KiwiDesk's Appearance setting instead: dark glass under
Dark, and under Light or System macOS's own choice, which the
bright tint normally holds at light. A fully transparent
`fill_color` leaves the glass clear. Ignored below macOS 26,
where the Settings toggle is hidden; the stored value still
round-trips so a profile stays portable.

The colored layer is drawn on the glass, beneath the items,
rather than behind it, and the bars, the overflow marks, their
list and the hover peek draw glass with the bright edge of a
focused window (#2569). How far the fill fades is
[`set_fill_fade`](#kiwishelfset_fill_fade). The hover peek and
the overflow mark's list fade from the shelf's edge too, but
never so far that their text stops reading.

A fill with no color is covered under
[KiwiShelf colours](#kiwishelf-colours).

Stood down, live, while macOS's Reduce transparency is on: the
bars draw their Boxed or Plain shape with the `fill_color` at
full alpha, the panel its plain material, and the drag visuals
and the sticky mark their flat look. The stored values are
untouched, so the glass and the alpha return the moment the
setting goes off (#1374).

The Space switch's plates draw their material then too.

While Reduce transparency is on, the panel and the plates wear
the fill, opaque, where
[`set_tint_hub_and_plates`](#kiwishelfset_tint_hub_and_plates) is
on.

The [drag ghost](#drag--drop-rearranging) is such a plate, so it
draws the same way.

Settings has no KiwiShelf row for this (#1307): one **Liquid
Glass** switch on Looks &amp; Animations writes this leaf, the
shortcuts panel's
([set_shortcut_panel_liquid_glass](#set_shortcut_panel_liquid_glass)),
the drag visuals' ([drag.set_liquid_glass](#dragset_liquid_glass))
and the sticky mark's
([sticky.set_liquid_glass](#stickyset_liquid_glass)) together,
and shows on only when all of them are on.

The slow-boot notice follows the shortcuts panel's.

So do the plates a Space switch slides.

This verb sets the
bars alone; setting them apart is a Lua-only state, and the
Settings switch then reads off and says so in its `?`.

**Example:**

```lua
kiwishelf.set_liquid_glass(true)
```

### kiwishelf.set_fill_fade

**Expects:** a number 0–100 (percentage; default `100`);
out-of-range values clamp.

**Does:** sets how far the shelf's
[`fill_color`](#kiwishelf-colours) fades across Liquid Glass
(#2569). `100` fades to an eighth of the fill's strength at the
far end. `0` draws one even color. The glass is never fully clear
at the far end. It sets the bars' fill, a hovered bar item's
[`hover_fill_color`](#kiwishelf-colours), a hidden shelf's handle,
the overflow marks and their list, the hover peek, and the panels
[`set_tint_hub_and_plates`](#kiwishelfset_tint_hub_and_plates)
tints. A hovered overflow count's chip fades the same way.

A hidden shelf's handle wears no fill now, so the fade no longer
reaches it.
 On
glass a hovered bar item's fill is held under the
same ceiling as `fill_color`, and the stored value is unchanged.
The drag visuals and the sticky mark keep their own fade.
The hover peek, the overflow mark's list, KiwiHub and the Space,
Desktop and layout plates stop fading where their text would stop
reading, at a higher floor while macOS's Increase contrast is on.
No effect while the glass is off or the fill has no color.
Stored as `kiwishelf.fill_fade`.

Where that fade stops is
[`set_reading_contrast`](#kiwishelfset_reading_contrast).

The GUI twin is **Fill fade** under the **Liquid Glass** switch
on Looks &amp; Animations, reading **Off** at `0`; it is hidden
below macOS 26 and greys while glass is off or stood down, or
while the fill has no color.

**Example:**

```lua
kiwishelf.set_fill_fade(40)
```

### kiwishelf.set_tint_hub_and_plates

**Expects:** `true` or `false` (default `true`).

**Does:** `true` gives [KiwiHub](#kiwihubshow), the Space,
Desktop and layout plates, and the plates a Space switch slides
the shelf's [`fill_color`](#kiwishelf-colours) on clear Liquid
Glass, fading top to bottom as
[`set_fill_fade`](#kiwishelfset_fill_fade) says, with the bright
edge of a focused window (#2569). KiwiHub and the Space, Desktop
and layout plates then draw their text in the shelf's
`item_color`, dimmer for secondary text. KiwiHub's selected row takes `highlight_color` with
black or white text, whichever reads on it, and a hovered row
takes `hover_fill_color` and `hover_item_color`. A light fill
keeps the glass of KiwiHub and those plates light, and a dark
fill keeps it dark, whatever Settings' Appearance says.
They draw as with `false` while the fill has no color.

The [drag ghost](#drag--drop-rearranging) wears the fill the same
way, as the plates a Space switch slides.

While their glass is off, and below macOS 26, they wear the fill
at its own alpha, as one even color over their blurred
background, with the same text and row colors and no bright edge.
Their background is light under a light fill and dark under a
dark one. While macOS's Reduce transparency is on, the fill is
opaque.

`false` draws them in frosted, untinted glass that follows
Settings' Appearance, with KiwiHub's kiwi-green selection. The
glass itself turns on and off with
[`set_shortcut_panel_liquid_glass`](#set_shortcut_panel_liquid_glass).
Stored as `kiwishelf.tint_hub_and_plates`.

The GUI twin is **Tint KiwiHub and plates** under the **Liquid
Glass** switch on Looks &amp; Animations; it greys while the
fill has no color.

The row shows on every macOS and stays live while glass is off
or macOS's Reduce transparency is on.

**Example:**

```lua
kiwishelf.set_tint_hub_and_plates(false)
```

### kiwishelf.set_reading_contrast

**Expects:** a contrast ratio from `1` to `4.5` (default `2.2`);
outside that range it is clamped.

**Does:** sets the contrast the text on the hover peek, the
overflow mark's list, [KiwiHub](#kiwihubshow) and the Space,
Desktop and layout plates keeps where
[`set_fill_fade`](#kiwishelfset_fill_fade) fades their fill
(#2569). Their fade stops at the strength that holds their
dimmest text at this ratio over a white or a black window. `1`
leaves the full fade. A ratio the fill cannot reach draws it
flat, with no fade. While macOS's Increase contrast is on the
floor is at least `3`, which draws the default fill flat. No
effect while the glass is off or the fill has no color, nor on
KiwiHub and the plates while
[`set_tint_hub_and_plates`](#kiwishelfset_tint_hub_and_plates) is
off. Stored as `kiwishelf.reading_contrast`.

Settings has no row for it. A look carries it beside the fill.

**Example:**

```lua
kiwishelf.set_reading_contrast(3)
```

### kiwishelf.set_background_fit

**Expects:** `"full"` or `"hug"` (default `"hug"`).

**Does:** sets how far the one plate reaches under `plain` (and
the Liquid Glass finish over it). `hug` wraps the run — both
sections while both show — plus one item gap per end. `full`
spans the whole edge. A section whose items overflow fills its
part of the edge, so the plate reaches across it either way.
Inert under `boxed` (the Settings control greys there).

**Example:**

```lua
kiwishelf.set_background_fit("full")
```

### kiwishelf.set_corner_roundness

**Expects:** a number 0–100 (percentage; default `50`).

**Does:** sets the corner rounding of the plates and item boxes
of both bars, where 0 = square and 100 = a full capsule
(radius = thickness/2). Values above `100` render as `100`.

**Example:**

```lua
kiwishelf.set_corner_roundness(50)
```

### kiwishelf.set_border

**Expects:** `true` or `false` (default `false`).

**Does:** strokes a line around the plate, or around each item's
box under `boxed` (the Space Bar's front-app segment included),
on the same rounded corners. It sits exactly on the edge, never
inset, so under Liquid Glass it strengthens the glass's own rim;
it takes no tint and stays under Reduce transparency. The width
and the [`border_color`](#kiwishelf-colours) are kept while it is
off.

The active item's box drops it under the `outline` indicator,
which already strokes that edge.

**Example:**

```lua
kiwishelf.set_border(true)
```

### kiwishelf.set_border_width

**Expects:** points, 1–4 (default `1`); values outside the range
are clamped.

**Does:** sets the width of the
[border](#kiwishelfset_border).

**Example:**

```lua
kiwishelf.set_border_width(2)
```

### kiwishelf.set_highlight_width

**Expects:** points, 1–6 (default `2`); values outside the range
are clamped.

**Does:** sets how heavy both bars' active indicator draws: the
outline's stroke width, and the edge mark in proportion (half as
thick again, so the default draws a 3 pt mark). Which of the two
each bar uses is its own `set_active_indicator`, and its colour
is the [`highlight_color`](#kiwishelf-colours).

**Example:**

```lua
kiwishelf.set_highlight_width(3)
```

### kiwishelf.set_handle_thickness

**Expects:** points, 2–6 (default `5`); a value is rounded to a
whole point and kept within the range.

**Does:** sets how thick an Auto bar's handle and the Pocket's tab
draw at the screen edge. The handle stays flush on the edge and
reserves no room. A look carries it.

**Example:**

```lua
kiwishelf.set_handle_thickness(4)
```

### kiwishelf.set_item_gap

**Expects:** points (default `6`; a negative value is raised to
`0`).

**Does:** sets the gap between items, Space items and App Bar
items alike, and between the two bars while both show.

**Example:**

```lua
kiwishelf.set_item_gap(6)
```

### kiwishelf.set_font_size

**Expects:** points; `0` (default) means auto.

**Does:** if `0`, each bar's text scales with the thickness; any
positive value pins the font size for both bars.

An automatic font size follows the
[`glyph_size`](#kiwishelfset_glyph_size) where one is set: Space
numbers draw at about half of it and titles at about 0.42 of it.

**Example:**

```lua
kiwishelf.set_font_size(0)
```

### kiwishelf.set_font_family

**Expects:** a font family name (default `"System"`).
`"System"` and `"System Monospaced"` name the system's own faces;
any other name is an installed family, as Font Book lists it.

**Does:** sets the typeface of both bars' text — Space
identifiers, window titles and counts. App icons and App Font
glyphs keep their own. A chosen family draws counts with digits
of one width where it has them; the system families keep their
own figures. A
family that is not installed draws `"System"` and is reported in
Config Issues; the stored name is kept, so installing the family
brings it back.

**Example:**

```lua
kiwishelf.set_font_family("Menlo")
```

### kiwishelf.set_font_weight

**Expects:** a weight from `100` to `900` (default `400`), or one
of the names `"ultralight"` (100), `"thin"`, `"light"`,
`"regular"`, `"medium"`, `"semibold"`, `"bold"`, `"heavy"` and
`"black"` (900), in any case; a number outside the range is
clamped.

**Does:** sets how heavy both bars' text draws. A variable family
(the system's own among them) draws the exact weight; one without
a weight axis draws its installed face nearest to it. The weight
is kept as set, so switching to another family and back restores
it.

**Example:**

```lua
kiwishelf.set_font_weight("semibold")
```

### kiwishelf.set_icon_source

**Expects:** `"app_image"` or `"app_font"` (default
`"app_image"`).

**Does:** sets how app icons are drawn on both bars and in the
shortcuts panel's Apps section. `app_image` shows the app's icon as
macOS provides it, which follows the system-wide Icon & widget
style the user picked; the system's Dark, Clear and Tinted looks
are not separate choices
([Accepted limitations](accepted-limitations.md)). `app_font`
shows a monochrome symbol from the bundled [SketchyBar App
Font](https://github.com/kvndrsslr/sketchybar-app-font) instead,
colored by the shelf's item colours; apps without a symbol keep
their icon. On the Space Bar, an app with no image falls back to
the App Font either way.

**Example:**

```lua
kiwishelf.set_icon_source("app_font")
```

### kiwishelf.set_dim_factor

**Expects:** a number 0.05–1 (default `0.4`); out-of-range
values clamp.

**Does:** sets the opacity of untinted idle content on both bars
— an emoji identifier or app image on a Space you are not on, an
App Bar item's icon and count badge; tinted content
takes the item
colour instead. The Space Bar's middle tier is
[`space_bar.set_active_dim_factor`](#space_barset_active_dim_factor).
Lua-only (no GUI).

On the App Bar the dim marks a window that is not fully on screen
— in monocle every window but the one shown, in scrolling a column
cut by the screen's edge or stacked behind another, and a float the
screen's edge cuts or the focused window covers. A fully visible
item stays undimmed whether or not it holds the focus. A float or a
window KiwiDesk does not manage covering a tile does not count.

**Example:**

```lua
kiwishelf.set_dim_factor(0.4)
```

### kiwishelf.set_reveal_timeout

**Expects:** seconds, 0–60 (default `0`); out-of-range values
clamp.

**Does:** how long a shelf
[`space_bar.toggle_reveal`](#space_bartoggle_reveal) or
[`app_bar.toggle_reveal`](#app_bartoggle_reveal) revealed stays
shown. `0` keeps it until the next call; above `0` it hides after
that many seconds, or at once on the next call. A shelf the
pointer is over when the time runs out stays until the pointer
leaves.

**Example:**

```lua
kiwishelf.set_reveal_timeout(5)
```

### kiwishelf.set_reveal_style

**Expects:** `"slide"`, `"grow"`, `"unfold"` or `"fade"`
(default `"slide"`).

**Does:** how an `"auto"` or `"hidden"` bar comes onto an edge
that shows nothing else. `"slide"` brings the whole bar in from
the screen's edge — out from under the menu bar where it shows —
and back out; `"grow"` grows the bar out of its handle — from the
screen edge where it has none — and back into it; `"unfold"`
stretches the handle along the edge to the bar's length, then
deepens it to the bar, and back; `"fade"` fades the bar in
where it stands, and out. A `"hidden"` bar has no handle, so
`"grow"` and `"unfold"` start from the middle of its screen edge.
A bar shown beside an `"always"` bar joins it instead, whichever
style. Each plays with Reduce Motion on too. On a `"boxed"` shelf
`"unfold"` springs each box out of the handle to its place.

An `"auto"` bar's handle already runs the bar's length, so
`"unfold"` only deepens it.

On a `"boxed"` shelf `"grow"` plays as `"unfold"`.

From Lua this call reports nothing; from the CLI or an AI app,
see [Raw IPC Protocol](cli.md#raw-ipc-protocol).

**Example:**

```lua
kiwishelf.set_reveal_style("grow")
```

### kiwishelf.set_pocket_edge

Replaces `pocket.set_edge`, which is now refused with a Config
Issue naming this verb; a saved profile keeps its edge.

**Expects:** `"top"`, `"bottom"`, `"left"` or `"right"` (default
`"bottom"`; the starter setup seeds `"top"`).

**Does:** sets the screen edge the [pocket](#pocket) sits on, on
every screen.

Where a bar shows on that edge, the pocket is a section of
KiwiShelf. On any other edge, how it rests is
[`kiwishelf.set_pocket_visibility`](#kiwishelfset_pocket_visibility)'s.

[`kiwishelf.set_pocket_position`](#kiwishelfset_pocket_position)
places it. A look carries it.

**Example:**

```lua
kiwishelf.set_pocket_edge("right")
```

**Per screen:** a second argument names a screen, in the forms
[`space_bar.set_edge`](#space_barset_edge) takes, and the pocket takes
that edge on that screen alone. The screens are judged and collapse as
a bar's are; a call without a screen sets every screen and clears
their own edges, and a look leaves each screen's own untouched. The
edges are stored per profile under `kiwishelf.pocket_edge_override`,
keyed by screen number. Settings ▸ Bars & Pocket writes them
as the Pocket's **Position** in **Each bar and Pocket**: under **All
screens** for every screen at once, and for one screen once the
**Screen or area** picker picks it; KiwiShelf's **Position**
sets the pocket's edge with both bars'.

```lua
kiwishelf.set_pocket_edge("left", "LG HDR 4K:3840x2160")
```

### kiwishelf.set_pocket_position

Replaces `pocket.set_position`, which is now refused with a Config
Issue naming this verb; a saved profile keeps its position.

**Expects:** a number from `0` to `100` (default `82`); outside
that range it is clamped.

**Does:** sets where along its edge the [pocket](#pocket) sits, in
percent: `0` is the left or top end, `100` the right or bottom
end. It is kept on screen at either end. A look carries it.

Under `"hidden"`
([`kiwishelf.set_pocket_visibility`](#kiwishelfset_pocket_visibility))
the pocket stands at the position on every edge. Otherwise, on an
edge where a bar shows, it takes the shelf's nearer end instead — its
start below `50`, its end from `50` — outside the bars' items, so it
stays put while they scroll; on
any other edge no bar shows, the handle, or the pocket where it rests
whole, stands at the position.

On an edge where an `"auto"` bar rests hidden, the handle, or under
`"always"` the whole mark, stands instead in its own slot beside the
bar's handle, and stays there while the bar comes in and goes: a bar
coming in never brings the pocket.

**Example:**

```lua
kiwishelf.set_pocket_position(50)  -- mid-edge, or a bar's end
```

### kiwishelf.set_pocket_visibility

Replaces `pocket.set_capacity`, which is now refused with a Config
Issue naming this verb.

**Expects:** `"always"`, `"auto"` or `"hidden"` (default `"always"`).

**Does:** sets when the [pocket](#pocket) shows, per profile. On an
edge where a bar shows at rest, `"always"` and `"auto"` both make
the pocket a section of KiwiShelf. On any other edge:

- `"always"` stands the whole pocket at rest, faded while empty
  until you point at it or drag a window over it.
- `"auto"` leaves its handle; pointing at the handle brings the
  pocket up out of it.
- `"hidden"` draws nothing and keeps no strip, with windows inside
  or not.

Under `"always"` and `"auto"` the pocket stays on every screen at
[`kiwishelf.set_pocket_edge`](#kiwishelfset_pocket_edge) and
[`kiwishelf.set_pocket_position`](#kiwishelfset_pocket_position),
with no count, except where KiwiShelf stands down for a native
full-screen window or a presentation.

Over a maximized window, a Monocle Space with
[`monocle.set_maximize_windows`](#monocleset_maximize_windows) on
included, it rests as its handle at the screen edge while
[`kiwishelf.set_maximized_visibility`](#kiwishelfset_maximized_visibility)
is `"auto"`; under `"hidden"` it shows there only for a window drag,
a window going in or out, its keys or its list.

Windows keep clear of the
resting handle or pocket unless `reserve` is off for every bar on
that edge, or on an edge no bar sits on, for both bars.

The resting handle no longer keeps windows clear: it floats over
them as a bar's handle does, and its tab takes a bar handle's ink
and depth. Only the whole pocket under `"always"` keeps its strip.

A click on
the pocket lists the windows inside by app; a row takes its window
out. Below them, under **Pocket Keys**, the list shows each app's own
pocket window ([`pocket_app`](#pocket_app)); its row takes it out
too, and its shortcut still puts it away.

Under `"hidden"` the pocket stands only while a window goes in or
out
([`animations.set_on_state_change`](#animationsset_on_state_change)),
while you drag one, or for
[`pocket.toggle_list`](#pockettoggle_list). It has no handle: it
slides out of its edge at the position, just inside the bar on an
edge where one sits, moving no bar, and otherwise one outer margin
in from the screen edge. An `"auto"` bar on its edge comes in
alone.

While
[`kiwishelf.set_pocket_drag_reveal`](#kiwishelfset_pocket_drag_reveal)
is `false`, a window drag brings no pocket: a `"hidden"` one stays
away, an `"auto"` handle stays down and takes no drop, and the
drag-time drop target below holds only for a pocket already showing.

On a handle the kiwis peek out as the pointer reaches it, and the
pocket comes up once the pointer rests there for 0.15 s, at once
on a push against the edge or a window drag. Under Reduce Motion
the kiwis do not peek.

On a handle the hover moves nothing: an empty pocket's tab goes to
full strength in place. Within about 24 points of the edge over the handle, the
pocket waits 0.15 s, then rises over the next 0.25 s. On the tab it
rises faster, a whole rise taking 0.15 s, and one already under way
goes on at that pace from where it is; leaving before it is up
sinks it back. A push against the edge brings it up at once only
where nothing lies between the handle and the screen's edge and no
other screen continues past it. On the edge the Dock auto-hides on,
and on the top edge while the menu bar hides, the outermost row is
macOS's. Under Reduce Motion the pocket does not rise part way: the
tab fills over the wait as a bar's handle does, and the pocket
comes up when it is full. With KiwiDesk's animations off, or the
reveal off, the tab shows full at once for the wait, as a bar's
handle does, and the pocket comes up when the wait ends.
An empty pocket fades its kiwis and rests its tab like a bar's
handle; a pocket holding something rests its tab at full strength.
A risen pocket sinks back into its handle when it goes to rest.

While you drag a window, under any value, the pocket comes up on
every screen as a drop target, and a drop on it pockets that window
as [`pocket`](#pocket) naming it would; where the pocket would
refuse it, the pocket does not light and the window goes back. A
drag that starts with the pointer over the pocket takes no drop
there until the pointer has left it.

[`kiwishelf.set_pocket_drag_reveal`](#kiwishelfset_pocket_drag_reveal)
turns that drag-time pocket off.

Settings ▸ Bars & Pocket writes it as the Pocket's
**Show**; KiwiShelf's **Show** sets it
with the bars' visibilities. A look never carries it.

**Example:**

```lua
kiwishelf.set_pocket_visibility("auto")
```

### kiwishelf.set_pocket_drag_reveal

**Expects:** `true` or `false` (default `true`).

**Does:** sets, per profile, whether a window drag brings the
[pocket](#pocket) out as a drop target
([`kiwishelf.set_pocket_visibility`](#kiwishelfset_pocket_visibility)).
`false` leaves a `"hidden"` pocket hidden during a drag and an
`"auto"` pocket's handle down, and that handle takes no drop. A
pocket already showing — `"always"`, or held out by its list or a
window going in or out — still takes a drop. Its keys, its list and
[`pocket`](#pocket) reach it either way.

Settings ▸ Bars & Pocket writes it as **Show the Pocket
while dragging a window**. A
look never carries it.

**Example:**

```lua
kiwishelf.set_pocket_drag_reveal(false)
```

### kiwishelf.set_maximized_visibility

**Expects:** `"auto"` or `"hidden"` (default `"auto"`).

**Does:** sets, per profile, how the bars behave while a window is
maximized: by [`toggle_maximized`](#toggle_maximized), a Height or
Width maximize reaching a bar's strip,
[`monocle.set_maximize_windows`](#monocleset_maximize_windows) or
[`kiwivision.set_maximize`](#kiwivisionset_maximize). Under either
value both bars and the pocket reserve nothing, and a bar's
shortcut shows it over the window.

- `"auto"` rests each bar as its handle over the window and brings
  it in as an `"auto"` bar comes in
  ([`space_bar.set_visibility`](#space_barset_visibility)), save
  that over the window only the handle itself counts as near the
  edge.
- `"hidden"` leaves only the shortcuts.

A bar set to `"hidden"` stays hidden under `"auto"` as well, while a
bar set to `"always"` comes in like an `"auto"` one.

The pocket follows the same value: under `"auto"` a pocket not set
to `"hidden"` rests as its handle at the screen edge, where it rests
over any window, and comes out from there; under `"hidden"` it rests
nowhere. A bar still comes in alone, and the pocket's keys, its list
and a window drag reach it under either value.

Settings ▸ Layout
Defaults ▸ Maximize writes it as **Show bars at the screen edge**,
greyed while the Space Bar and every App Bar are `"hidden"`. A look
never carries it.

The row greys only while the pocket is `"hidden"` too.

**Example:**

```lua
kiwishelf.set_maximized_visibility("hidden")
```

### kiwishelf.set_menu_bar_icon

**Expects:** `"auto"`, `"logo"`, `"identifier"` or `"layout"`
(default `"auto"`).

**Does:** sets, per profile, what KiwiDesk's icon in the menu bar
shows.

- `"auto"` shows the KiwiDesk logo while each screen's Space Bar is
  drawn at rest, and lists a screen's current Space wherever its
  Space Bar is not
  ([`space_bar.set_visibility`](#space_barset_visibility)).
- `"logo"` always shows the KiwiDesk logo.
- `"identifier"` lists every screen's current Space, whatever its
  Space Bar does: the Space's icon, else its name.
- `"layout"` lists every screen's current Space as the symbol of the
  layout it uses, the symbol
  [`space_bar.set_item_label`](#space_barset_item_label)`("layout")`
  draws.

Several screens are listed in the order the screens are arranged,
with a thin line between them. A Space with tiling off adds the
pause symbol after its glyph. While a layer other than `default` is
on, its glyph leads the listed Spaces; where no Space is listed, a
layer with an icon shows its icon in place of the logo.

Settings ▸ Bars & Pocket ▸ KiwiShelf writes it as **Menu bar icon**
under **When a bar is out of view**. A look never carries it.

**Example:**

```lua
kiwishelf.set_menu_bar_icon("layout")
```

### KiwiShelf colours

Same `#RRGGBB` / `#RRGGBBAA` grammar as every other color
setting. One set of colours serves both bars; the focused
window's colour is the Space Bar's own
([`space_bar.set_focused_item_color`](#space_barset_focused_item_color)).


So is the front-app segment's indicator colour
([`space_bar.set_focused_highlight_color`](#space_barset_focused_highlight_color)),
which follows the focused window's colour until you set it.


- `kiwishelf.set_fill_color` — the plate's one fill, or each
  item's box under `boxed` (default `#14201CB3`, dark moss at 70%
  opacity; every bundled palette's fill carries that same alpha).
  With the `liquid_glass` finish on it tints the glass, and a
  dark fill selects the dark glass variant
  ([Liquid Glass](#kiwishelfset_liquid_glass)). Under glass its
  opacity at the shelf's edge is held under a ceiling: a fill
  below it renders as you picked it, a more opaque one is capped,
  and the stored value is unchanged either way (Boxed/Plain use
  it in full, flat). While macOS's Reduce transparency is on,
  Boxed/Plain draw it at full alpha instead.
- `kiwishelf.set_item_color` — the items' text and glyphs
  (default `#EAF3EE`). An identifier on a Space you are not on
  draws it at 60% of its own alpha, and the divider between the
  two bars draws it at a fixed alpha of its own.
- `kiwishelf.set_active_item_color` — the active item: the
  current Space's identifier and glyphs, the focused window's
  App Bar item (default `#8DB354`, kiwi green).
- `kiwishelf.set_highlight_color` — both bars' active indicator,
  the outline or the edge mark (default `#8DB354`).
- `kiwishelf.set_hover_fill_color` /
  `kiwishelf.set_hover_item_color` — hover feedback on clickable
  items (defaults `#AACB5D80` and `#EAF3EE`); the App Bar's
  active item shows no hover and ignores clicks.
- `kiwishelf.set_group_badge_color` /
  `kiwishelf.set_group_badge_text_color` — the count and `+n`
  overflow badges (defaults `#636366` and `#FFFFFF`); on a Space
  you are not on they take [`dim_factor`](#kiwishelfset_dim_factor).

A `fill_color` with no color — 0% opacity, an empty string or a
value that does not parse — draws no plate on the solid path,
so the items sit on the wallpaper even under Reduce
transparency, and plain clear glass with nothing pinned under
[Liquid Glass](#kiwishelfset_liquid_glass), never a fallback
color, and leaves KiwiHub and the plates
[`set_tint_hub_and_plates`](#kiwishelfset_tint_hub_and_plates)
tints untinted. Settings' **No Color**, on the Fill well's menu,
sets the fill's opacity to 0 and keeps its hue.

An App Bar window not fully on screen draws its title and glyph in
the same idle ink as an identifier on a Space you are not on:
`kiwishelf.set_item_color` at 60% of its own alpha. A fully visible
one draws them in the item colour, and the focused one in
`active_item_color`.

`kiwishelf.set_border_color` sets the
[border](#kiwishelfset_border)'s colour (default `#EAF3EE59`, the
item colour at 35% opacity). Every bundled palette carries one.
`kiwishelf.set_handle_color` sets the colour of the handle an
[`"auto"`](#space_barset_visibility) bar leaves at its edge while it
hides, and of its progress fill and the pocket's tab. A picked
colour fills in itself and rests a shade toward the neutral fine
line of the opposite tone beside it — darker for a light colour,
lighter for a dark one — both at its own opacity.
`""` (the default) is Automatic: the system label colour, which
follows light and dark mode. Every bundled palette, and a first run's
config, sets it to the palette's own `active_item_color`, or a
stronger shade of it where that colour fills too faintly (Glass's
green paints `#7DBB2A`).

**Example:**

```lua
kiwishelf.set_fill_color("#14201CB3")
kiwishelf.set_active_item_color("#8DB354")
```

### Retired bar verbs

These verbs are retired. A call in `init.lua` is reported in
Config Issues, naming what replaces it where something does;
over the CLI it fails with
`<verb> was retired — use <replacement>`, or, for
`space_bar.set_item_size`, `…: a Space item's length follows its
content`.

- `space_bar.set_<field>`, `app_bar.set_<field>`,
  `monocle.set_app_bar_<field>` and `scroll.set_app_bar_<field>`
  for `alignment`, `thickness`, `outer_margin`,
  `inner_margin`, `background_style`, `liquid_glass`,
  `background_fit`, `corner_roundness`, `item_gap`, `font_size`,
  `icon_source`, `dim_factor`, and the colours `item_color`,
  `active_item_color`, `highlight_color`, `hover_fill_color`,
  `hover_item_color`, `fill_color`, `group_badge_color` and
  `group_badge_text_color` → `kiwishelf.set_<field>`.
- `app_bar.set_item_size`, `monocle.set_app_bar_item_size` and
  `scroll.set_app_bar_item_size` → that bar's `title_cap`
  ([`app_bar.set_title_cap`](#app_barset_title_cap)): an App Bar
  slot's width follows the title cap, its one width control.
- `space_bar.set_item_size` → nothing: a Space item's length
  follows its content.
- `space_bar.set_title_cap` →
  [`space_bar.set_front_app_title_cap`](#space_barset_front_app_title_cap).

`kiwishelf.set_edge` is retired too → `space_bar.set_edge`: each
bar sets its own edge again, and `app_bar.set_edge` is the App
Bar's. `monocle.set_app_bar_edge` and `scroll.set_app_bar_edge`
stay retired and now name `app_bar.set_edge`, since no layout
sets the App Bar's edge for itself. A saved profile or backup is
rewritten once, and every setup keeps its bars where they were: a
stored KiwiShelf edge becomes both bars' edge, and a profile from
before KiwiShelf keeps each bar's own edge — the App Bar at the
bottom where it stored none.

`app_bar.set_content`, `monocle.set_app_bar_content` and
`scroll.set_app_bar_content` are retired → nothing: the App Bar
always draws each item's icon and title, and a vertical one its
icon alone. Over the CLI each fails with `…: the App Bar always
draws each item's icon and title`. A saved profile drops its
stored `content` once, and a backup as it is read, so a bar that
showed only titles gains its icons, and one that showed only icons
gains its titles.

The `gap` active indicator is removed: `set_active_indicator`
and its per-layout twins refuse it, naming the values that
remain.

`init.lua` is not rewritten; a saved profile is, once, the first
time 2.0 reads it: the shelf takes the Space Bar's values,
colours and app glyph style included — the App Bar's where the
Space Bar is off, keeping the App Bar's old `bottom` edge where
it stored none — and every other copy is dropped, per-layout
App Bar colours with them, as is every stored `item_size`. Where
the Space Bar's item colour is the App Bar's at a lower alpha,
the shelf takes the App Bar's full colour, since an idle Space
identifier now dims it for you. A stored `gap` indicator becomes
`outline`, and an App Bar that names no indicator is given
`outline`, so only a fresh setup starts on the App Bar's new
`edge_mark` default. The Space Bar's stored `title_cap` becomes
its `front_app_title_cap`. Saved palettes are rewritten the same
way, and a palette file exported before 2.0 is converted as it
is imported. A profile, bundle or palette library 2.0 has
written is left as it is, and no longer opens in 1.x.

## App Bar

The **App Bar** lists the windows of the current space in the two
layouts that can hide one — **monocle** and **scrolling**. Click
an item to focus its window, drag it to reorder; a window in
native fullscreen has no item until it returns. With several
screens each screen shows its own bar, on that screen, for the
space it is showing, and dragging an item reorders that screen's
space.

The space's floating windows follow the row, past a thin line and
the floating symbol; they focus on a click, cannot be dragged, and
are never grouped.

The bar sits on [KiwiShelf](#kiwishelf), which sets its
thickness, margins, background, colours and app glyph style.
Everything else about it is **global**: `app_bar.set_*` sets
every layout's bar. Each layout decides whether it shows one and
may override the App Bar's own fields for itself ([Per-Layout
App Bar Overrides](#per-layout-app-bar-overrides)).

Each item shows its window's icon and **title** — the window's
own title, not its app name; on a `left` or `right` edge it shows
the icon alone. The app name appears, never shortened, in two
places:

- a **grouped** item (its members show titles once it expands);
- a window whose title is **empty** — some apps (Electron and
  WebKit ones especially) report no title until well after the
  window opens.

### app_bar.set_edge

**Expects:** `"top"`, `"bottom"`, `"left"`, or `"right"`
(default `"top"`; the starter setup seeds `"bottom"`).

Then, optionally, a screen, named as
[`space_bar.set_edge`](#space_barset_edge) names one.

**Does:** sets the screen edge the App Bar sits on, for every
layout — no layout sets its own. On the Space Bar's edge the two
share one [KiwiShelf](#kiwishelf); on another edge each bar is
its own, reserved as KiwiShelf describes. The edge is absolute —
it does not follow a layout's orientation.

**Example:**

```lua
app_bar.set_edge("bottom")
```

With a screen, the edge is that screen's alone, as
[`space_bar.set_edge`](#space_barset_edge) describes.

```lua
app_bar.set_edge("right", "LG HDR 4K:3840x2160")
```

### app_bar.set_reserve

**Expects:** boolean (default `true`).

**Does:** sets whether the layout gives up the App Bar's strip.
With `false` the bar still shows but draws over the windows:
tiled windows and floats use the strip as free room, and showing
or hiding the bar no longer moves a window.

The cost: the bar's panel spans its whole strip and takes the
mouse there, so what lies under the strip can no longer be
clicked through it — title bars under a top bar, status and
scroll bars under a bottom one, the window edges under a left or
right one.

On an edge the two bars share, the strip stays reserved while
either bar reserves it, so `false` frees it only when the
Space Bar on that edge reserves nothing either — hidden with no
pocket resting there, or
its own [`space_bar.set_reserve`](#space_barset_reserve) off.

Global only: no layout sets its own.

**Example:**

```lua
app_bar.set_reserve(false)
```

### app_bar.toggle_reveal

**Expects:** nothing.

**Does:** as [`space_bar.toggle_reveal`](#space_bartoggle_reveal),
for the App Bar of the active Space's layout. Fails where that
layout carries no App Bar, or where its App Bar is `"always"`.

It fails with a pill too where the Space holds no window, so the
App Bar has nothing to show.

It fails with a pill first while a maximized, full-screen or
presenting window fills the screen, as the Space Bar's call does.

A maximized window no longer refuses it, as for the Space Bar.

**Example:**

```lua
app_bar.toggle_reveal()
```

### app_bar.set_active_indicator

**Expects:** `"outline"` or `"edge_mark"` (default
`"edge_mark"`).

**Does:** how the focused window is marked, in KiwiShelf's
[`highlight_color`](#kiwishelf-colours). It combines freely with
`background_style`:
- **outline** — an outlined border around the active item.
- **edge_mark** — an accent bar on the active item's
  window-facing edge.

**Example:**

```lua
app_bar.set_active_indicator("outline")
```

### app_bar.set_title_cap

**Expects:** a character count, 8–80 (default `10`). Values
outside the range are clamped.

**Does:** sets how much of a window's title an item shows;
longer titles are cut at the end and marked with an ellipsis. A
title is also cut where it does not fit its slot; only the
title shrinks, never the icon.

Every slot is as long as this many characters of the bar's font
beside the icon, whatever the titles read — at least the icon
square and at most a quarter of the whole KiwiShelf edge — so a
longer title ends in "…", a shorter one draws right after the
icon with the two centred in the slot, and a change of title
never moves the App Bar or the shelf beside it. The cap is the
App Bar's one size control; items that do not fit scroll instead
of shrinking.

**Example:**

```lua
app_bar.set_title_cap(25)
```

### app_bar.set_group_adjacent_windows

**Expects:** `true` or `false` (default `true`).

**Does:** if true, collapses adjacent same-app windows into one
item with a count badge; same-app windows that are not adjacent
stay separate.

Clicking a grouped item lists its windows. Picking one focuses it
and expands the group into its members; focus leaving the group
collapses it again.

**Example:**

```lua
app_bar.set_group_adjacent_windows(true)
```

### Per-Layout App Bar Overrides

Each bar-hosting layout (monocle, scrolling) sets its own App
Bar `visibility` — `"always"`, `"auto"` or `"hidden"`, as
[`space_bar.set_visibility`](#space_barset_visibility) — and can
override the App Bar's own fields for itself: `active_indicator`,
`title_cap` and `group_adjacent_windows`. Only these two layouts
show a bar, so only they expose `set_app_bar_*`. Unset fields
inherit the global value.
[KiwiShelf](#kiwishelf)'s fields — its colours, glyph style and
`dim_factor` included — take no per-layout override. The
overrides are the same setters prefixed with the layout name:

- `monocle.set_app_bar_visibility`,
  `monocle.set_app_bar_title_cap`, etc.
- `scroll.set_app_bar_visibility`,
  `scroll.set_app_bar_active_indicator`,
  `scroll.set_app_bar_group_adjacent_windows`, etc.

The App Bar's edge ([`app_bar.set_edge`](#app_barset_edge)) takes
no per-layout override either.

A layout's `set_app_bar_visibility` takes an optional screen,
named as [`space_bar.set_edge`](#space_barset_edge) names one: with
it, the visibility is that layout's on that screen or area alone,
and the layout's other screens keep its own value. These values
are stored per profile under `<layout>.app_bar.visibility_override`,
keyed by screen number or area key. Without a screen, it sets the
layout's own visibility and clears that layout's screen values.
Settings ▸ Bars & Pocket writes them as **Show in
Monocle** and **Show in Scrolling** in **Each bar and Pocket** once
its **Screen or area** picker picks a screen or area; **Inherit**
there is no value of its own.

**Example:**

```lua
monocle.set_app_bar_visibility("always")
scroll.set_app_bar_visibility("hidden")
scroll.set_app_bar_title_cap(20)  -- override for scrolling
```

```lua
monocle.set_app_bar_visibility("hidden", "LG HDR 4K:3840x2160")
```

`monocle.set_app_bar_enabled` and `scroll.set_app_bar_enabled`
are retired: `false` is `"hidden"`.

An `auto` App Bar hides to a handle and comes in as the Space Bar
does ([`space_bar.set_visibility`](#space_barset_visibility)).

## Space Bar

The Space Bar (#293) lists, per screen, that screen's Spaces
in profile order: each item shows the Space's identifier (its
configured icon, else the plain digits of a numeric id or a
two-letter monogram of a named one), a divider, then a glyph per
window. Adjacent windows of the same app share one glyph with a
count badge (non-adjacent duplicates stay separate); past the
glyph span ([`space_bar.set_glyph_span`](#space_barset_glyph_span))
the rest fold into a `+n` badge on each side, counting the hidden
windows. Clicking
a Space switches to it, and a group holding the focused window
stays collapsed and takes the focused accent. The user guide's
[Space Bar](user-guide.md#space-bar) section covers the badges,
what a click on a glyph does and the drag-onto-a-Space gesture.

Turning
[`space_bar.set_group_adjacent_windows`](#space_barset_group_adjacent_windows)
off gives each window its own glyph.

The bar is layout-independent and sits on
[KiwiShelf](#kiwishelf), which sets its thickness, margins,
background, colours and app glyph style; every `space_bar.*`
setting is global, with no per-layout override.

### space_bar.set_reserve

**Expects:** boolean (default `true`).

**Does:** sets whether the layout gives up the Space Bar's strip.
With `false` the bar still shows but draws over the windows:
tiled windows and floats use the strip as free room, and showing
or hiding the bar no longer moves a window.

The cost: the bar's panel spans its whole strip and takes the
mouse there, so what lies under the strip can no longer be
clicked through it — title bars under a top bar, status and
scroll bars under a bottom one, the window edges under a left or
right one.

On an edge the two bars share, the strip stays reserved while
either bar reserves it, so `false` frees it only when the
App Bar on that edge reserves nothing either — hidden with no
pocket resting there, or
its own [`app_bar.set_reserve`](#app_barset_reserve) off.

**Example:**

```lua
space_bar.set_reserve(false)
```

### space_bar.set_visibility

**Expects:** `"always"`, `"auto"` or `"hidden"` (default
`"always"`). Replaces the retired `space_bar.set_enabled`:
`false` is `"hidden"`.

The starter setup seeds `"auto"` for the Space Bar and for the
App Bar in monocle and scrolling.

**Does:**

- `"always"` keeps the bar shown and reserves its strip.
- `"auto"` hides it to its handle at its edge (below).
- `"hidden"` draws nothing and reserves nothing; only
  [`space_bar.toggle_reveal`](#space_bartoggle_reveal) shows it,
  in the same reveal style.

While [`kiwishelf.set_menu_bar_icon`](#kiwishelfset_menu_bar_icon)
is `"auto"`, its default, the menu bar shows the Space each screen
is on wherever its Space Bar is not drawn at rest.

An `"auto"` bar's handle is a thin line along the
bar's whole length, flush on the edge: a capsule in the label ink,
edged all round by a fine line of the opposite tone, as thick as
[`kiwishelf.set_handle_thickness`](#kiwishelfset_handle_thickness)
says. It
reserves nothing and floats over the windows; clicks pass through it
to the window beneath. With the pointer within about 24 points of
the edge along the bar, a progress fill runs along the handle
outward from the point nearest the pointer, and the bar comes in as
[`kiwishelf.set_reveal_style`](#kiwishelfset_reveal_style) says as
the fill completes: 0.4 s after the pointer came near, or 0.15 s
after it reaches the handle itself, within about 9 points of the
edge. The fill keeps its start while the pointer moves, restarts for
the other bar when the pointer crosses into that bar's part of the
edge, plays with Reduce Motion on, shows full at once while
KiwiDesk's animations or the reveal are off, and is dropped, with the bar
staying away, when the pointer leaves before it completes. Where
nothing stands between the bar and the screen's edge, and no other
screen continues past it, a push against that edge along the bar
brings it in at once — except on the Dock's edge while the Dock
hides itself and on the top edge while the menu bar does: there a
push belongs to macOS, and the bar stays away until the pointer
leaves the area near the edge. The bar goes back 0.5 s after the
pointer leaves it and the area near its edge, and stays while a bar
menu or a peek it opened is up.

On the pocket's edge, unless
[`kiwishelf.set_pocket_visibility`](#kiwishelfset_pocket_visibility)
is `"hidden"`, an `"auto"` or `"hidden"` bar's edge also keeps clear
of the pocket's resting handle or mark.

Only the whole mark keeps that edge clear now
([`kiwishelf.set_pocket_visibility`](#kiwishelfset_pocket_visibility)).

A window drag opens an `"auto"` Space Bar as the pointer does
above, so the window can be dropped on a Space
([`move_to_space`](#move_to_space)); a drag never opens the App
Bar, and a left drag that moves no window opens neither.

A shown `auto` or `hidden` bar draws over the windows, so a
reveal moves no window; setting the value moves the windows at
most once. A bar set not to reserve
([`space_bar.set_reserve`](#space_barset_reserve)) reserves
nothing in any mode.

An `"auto"` edge keeps no strip of its own: its windows reach
the edge.

Each bar keeps its own value. On an edge the two bars share, the
edge reserves for its more present bar: beside an `"always"` bar
an `"auto"` one stays shown, while a `"hidden"` one still shows
only on its shortcut. A second bar's shortcut shows it beside the
first. A look never carries the value.

Two `"auto"` bars on one edge draw two handles, each along its own
bar. The pointer opens one bar at a time: while a bar the pointer
opened is shown, the other's handle goes away. A bar its shortcut
shows leaves every other handle on the edge in place, the Pocket's
included, so the pointer can open the other bar beside it, and a
second press hides only that bar.

A revealed bar lands under its handle, in its share of the edge
beside its sibling's handle, where a long App Bar may scroll. A
Space Bar revealed beside the App Bar's handle draws no front-app
segment. Beside a `"hidden"` sibling an
`"auto"` bar's handle runs alone; the hidden bar, shown by its
shortcut, joins it side by side and the handle moves to its shared
place.

**Example:**

```lua
space_bar.set_visibility("auto")
```

**Per screen:** a second argument names a screen, in the forms
[`space_bar.set_edge`](#space_barset_edge) takes, and the value is
that screen's alone. Naming the bar's own value returns a screen to
it; a call without a screen sets every screen and clears their own
values. The values are stored per profile under
`space_bar.visibility_override`, keyed by screen number. Settings ▸
Bars & Pocket writes them as the Space Bar's **Show** in
**Each bar and Pocket** once its **Screen or area** picker picks a
screen or area.

```lua
space_bar.set_visibility("hidden", "LG HDR 4K:3840x2160")
```

### space_bar.toggle_reveal

**Expects:** nothing.

**Does:** shows or hides the Space Bar over the windows on the
screen the active Space lays out on, and no other bar. A shown bar
stays until the next call, or for
[`kiwishelf.set_reveal_timeout`](#kiwishelfset_reveal_timeout)
seconds where that is above 0. Fails, with a pill beside the bar,
where the Space Bar is `"always"`. VoiceOver's press on the Space
dots runs it too.

The dots are retired: VoiceOver's press on the Space Bar's handle
runs it.

It fails with a pill first while a window fills the screen, whether
maximized, full screen or a presentation, since the bars stay
hidden there.

A maximized window no longer refuses it: the bar comes in over the
window, whichever value
[`kiwishelf.set_maximized_visibility`](#kiwishelfset_maximized_visibility)
holds. Only a full-screen window or a presentation refuses it.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+b", function()
    space_bar.toggle_reveal()
end)
```

### space_bar.set_edge

**Expects:** `"top"`, `"bottom"`, `"left"`, or `"right"`
(default `"top"`).

Then, optionally, a screen, in the forms
[`move_space_to_display`](#move_space_to_display) takes — a
number, or a screen's fingerprint or name — or the fingerprint
of a screen that is not connected, kept for when it is.

**Does:** sets the screen edge the Space Bar sits on. On the App
Bar's edge the two share one [KiwiShelf](#kiwishelf); on another
edge each bar is its own, reserved as KiwiShelf describes. The
edge is absolute — it does not follow a layout's orientation.

**Example:**

```lua
space_bar.set_edge("left")
```

**Per screen:** with a screen, the bar takes that edge on that
screen alone. A screen with no edge of its own uses the bar's,
so a new screen needs no setup. Naming the bar's own edge
returns a screen to it. The screens judged together are the
active profile's screens, the connected ones and every screen
with an edge of its own: once all of them sit on one edge, that
edge becomes the bar's and the screens' own edges go, which
moves no screen; a screen on another edge keeps them apart. A
call without a screen sets the bar on every screen, clearing
their own edges. A look sets the bars' edges and leaves each
screen's own untouched. The edges are stored per profile, under
`space_bar.edge_override` and `app_bar.edge_override`, keyed by
screen number.

**Per area:** on a screen split into areas, each area has its own
edge. A screen named by number or by name sets every area of it;
its fingerprint names its first area alone, and an area is named
by its key, `fingerprint#id`, or its own name. An area with no
edge of its own uses the bar's. The areas are judged with the
screens, so the edges collapse only once every area sits on one
edge. Splitting an area in Settings gives the new area the edges
and visibilities of the area it came from; areas a
`set_display_areas` list creates start at the bars' own.

A screen's own edge and visibility belong to its screen number, not
to the screen: the bars' and the pocket's `edge_override` and
`visibility_override` maps are keyed by screen number, so a
renumber moves them with the number and another setup of the same
count takes them. A number or `"N#id"` is stored at once, even
before a screen is known; a fingerprint names the number its screen
holds now, a screen that is not connected the number the live
profile's first setup holding it gives it. Two screens of one model
read the lower number's values. `forget_monitor_set` drops only an
area's values the profile's splits no longer hold.

The maps are keyed by `"C/N"`, Screen N at C screens, and an
area's by `"C/N#id"`. A number or `"N#id"` given to a verb is
stored at the connected count, or, past the connected screens, at
the count of exactly that many; while `init.lua` loads before
any screen is known, it waits for the first screen report.
`forget_monitor_set` keeps every number up to each screen count the
profile knows.

```lua
space_bar.set_edge("top")
space_bar.set_edge("left", "LG HDR 4K:3840x2160")
```

### space_bar.set_glyph_span

**Expects:** an integer `1`–`12` (default `5`); out-of-range
values clamp.

**Does:** sets how many glyphs a Space item shows
around its focused app — the Space's system focus while it is
active, else the window it last focused. The rest sit behind a
`+n` badge on each side, and at either end of the row the badge
that side does not need becomes one more glyph, so the item keeps
one length as the focus moves. The span counts glyphs — windows,
or app *groups* while grouping is on — while each `+n` counts
its hidden *windows*. It limits glyphs per
Space only, not how many Spaces the bar shows. Replaces
`set_glyph_cap`, which now fails naming it.

A `+n` hides two glyphs or more: a side that would hide one
draws that glyph in the badge's place, so a row of span + 2
glyphs shows whole.

**Example:**

```lua
space_bar.set_glyph_span(8)
```

### space_bar.set_glyph_gap

**Expects:** points (default `0`; a negative value is raised to
`0`).

**Does:** sets the room between app glyphs inside a Space item,
and before its `+n` badge. `0` sets them side by side. The gap
between Space items themselves is the shelf's
[`item_gap`](#kiwishelfset_item_gap).

**Example:**

```lua
space_bar.set_glyph_gap(4)
```

### space_bar.set_inactive_content

**Expects:** `"apps"` or `"count"` (default `"apps"`).

**Does:** sets what a Space item draws while its screen shows
another Space. `"apps"` draws its app glyphs, like the shown
Space. `"count"` draws its identifier alone, with its window
count in a small disc on the identifier's corner (`9+` past
nine). Either way an empty Space draws no glyphs or disc, and its
identifier dimmer than an occupied one's, where the palette
leaves room for the step; a colour emoji icon keeps its colours. The
Space each screen shows always draws its glyphs, capped by
[`set_glyph_span`](#space_barset_glyph_span), and a collapsed Space
drops its sticky and floating badges.

**Example:**

```lua
space_bar.set_inactive_content("count")
```

### space_bar.set_item_label

**Expects:** `"identifier"` or `"layout"` (default
`"identifier"`).

**Does:** sets what names each Space item. `"identifier"` draws
the Space's icon, else its name, shortened to fit (up to three
digits of a number, the first two letters of a word). `"layout"` draws the symbol of the layout the Space uses
now — the one the Layout menu shows — and changes with it. The
app glyphs are unaffected, and VoiceOver still reads the Space's
name.

**Example:**

```lua
space_bar.set_item_label("layout")
```

### space_bar.set_active_indicator

**Expects:** `"outline"` or `"edge_mark"` (default
`"outline"`).

**Does:** how the active Space is marked, in KiwiShelf's
[`highlight_color`](#kiwishelf-colours).


The front-app segment wears the same indicator, in its own
[`focused_highlight_color`](#space_barset_focused_highlight_color).


**Example:**

```lua
space_bar.set_active_indicator("outline")
```

### space_bar.set_active_dim_factor

**Expects:** a number 0.05–1 (default 0.6).

**Does:** sets the opacity of an **unfocused window's glyph on the
active Space** — the middle dim tier, between the focused window
(1.0) and inactive Spaces
([`kiwishelf.set_dim_factor`](#kiwishelfset_dim_factor)).
Lua-only, clamped. Independent of the shelf's `dim_factor`: no
ordering is enforced, so a value below the outer tier inverts
the ladder.

The focused app's count badge on the active Space rests at this
opacity too while its icon stays full, and comes to full while
the pointer is on its glyph.

**Example:**

```lua
space_bar.set_active_dim_factor(0.6)
```

### space_bar.set_show_front_app

**Expects:** boolean (default `false`).

**Does:** shows a trailing front-app segment after the last
Space item — a divider, then the glyph and the **title** of the
focused window of the Space **this screen currently shows**
(per screen, not the globally frontmost app). A window with no
title yet falls back to its app's name. On vertical (left/right)
bars the segment is icon-only and the divider flips to a
horizontal rule.

The segment shows only while no App Bar is shown on that screen.

It is also hidden while an App Bar on that screen is set to
`"auto"`, on any edge; only a `"hidden"` App Bar leaves it room.

**Example:**

```lua
space_bar.set_show_front_app(false)
```

:::unreleased

### space_bar.set_show_lineup

**Expects:** boolean (default `true`).

**Does:** shows the current lineup in a cell beside the Spaces, on
every bar: its icon, else its name shortened as a Space's is, and
an hourglass for a temporary lineup. A current lineup wears the
current Space's indicator
([`space_bar.set_active_indicator`](#space_barset_active_indicator)).
On a `"boxed"` shelf the cell has a box like a Space's. It is there
only while a lineup for the number of screens connected exists, a
temporary one included. Click it to pick another lineup.

**Example:**

```lua
space_bar.set_show_lineup(false)
```

:::

### space_bar.set_front_app_title_cap

**Expects:** a character count, 8–80 (default `10`). Values
outside the range are clamped.

**Does:** sets how much of the focused window's title the
front-app segment shows. Inert while `show_front_app` is off —
nothing else on the Space Bar draws a title.

The segment is always as long as this many characters of the
bar's font: a longer title ends in "…", so a change of focus or
title never moves the Space Bar or the shelf beside it.

A shorter title draws right after the icon, the two centred in
the segment.

**Example:**

```lua
space_bar.set_front_app_title_cap(25)
```

### space_bar.set_group_adjacent_windows

**Expects:** boolean (default `true`).

**Does:** collapses adjacent windows of one app in a Space item
into one glyph with a count badge; clicking it focuses its
windows in turn and lists them beside the bar, each row focusing
its window. Off, each window
draws its own glyph and one click focuses it. `glyph_span` counts
glyphs either way.

**Example:**

```lua
space_bar.set_group_adjacent_windows(false)
```

### space_bar.set_hide_empty

**Expects:** boolean (default `false`).

**Does:** hides Spaces with no windows from the bar, except the
Space you are currently on, which always stays. Hidden Spaces
remain reachable by shortcut and by the
[Space step](#scroll-focus-and-space-step).

**Example:**

```lua
space_bar.set_hide_empty(true)
```

### space_bar.set_sticky_badge

**Expects:** boolean (default `true`).

**Does:** shows or hides the window-state badges on Space Bar
items: sticky windows wear a badge on their glyph's top-left
corner, floating windows on the bottom-left (the top-right
stays the group count). A grouped glyph aggregates its
windows' states — the badge means "at least one". Lua-only; the
Settings app offers no toggle for these badges.

A window out of the [pocket](#pocket) wears the pocket badge on the
bottom-left instead, and no sticky badge.

**Example:**

```lua
space_bar.set_sticky_badge(false)
```

### space_bar.set_spring_delay

**Expects:** milliseconds (default `1500`, clamped to
`1000`–`4000`).

**Does:** sets how long a window dragged onto a Space item must
hover before the view springs to that Space (the "hold to place"
half of the gesture — [Space Bar](user-guide.md#space-bar) in
the user guide). A quicker drop, before this delay, moves the
window without switching. The ring sweep around the item fills
over the same duration.

**Example:**

```lua
space_bar.set_spring_delay(1000)
```

### space_bar.set_focused_item_color

**Expects:** a hex color (`#RRGGBB` or `#RRGGBBAA`).

**Does:** sets the color of the focused window wherever the
Space Bar shows it: its glyph inside the active Space and the
front-app segment (default `#C2790A`, a different hue **and a
step darker** than the active-Space green). The rest of the
bar's three-state ladder is [KiwiShelf's](#kiwishelf-colours):
a Space you are not on draws `item_color` dimmed, the active
Space `active_item_color`. If you retune this, keep a lightness
gap from `active_item_color`; a lighter amber loses the
distinction.

**Example:**

```lua
space_bar.set_focused_item_color("#C2790A")
```

### space_bar.set_focused_highlight_color

**Expects:** a hex color (`#RRGGBB` or `#RRGGBBAA`), or `""`.

**Does:** sets the color of the front-app segment's active
indicator, the outline or edge mark that
[`space_bar.set_active_indicator`](#space_barset_active_indicator)
picks. `""`, the default, follows
[`focused_item_color`](#space_barset_focused_item_color), so the
segment's text and indicator share one color, the way the active
Space's do.

**Example:**

```lua
space_bar.set_focused_highlight_color("")
```


## Where New Windows Land

### set_new_window_placement_override

**Expects:**

- A space identifier.
- A placement value: `"first"`, `"last"`, `"before_focused"`, or
  `"after_focused"`.

**Does:** sets where new windows enter one space's order. Beats the
layout's default.

**Example:**

```lua
KiwiDesk.set_new_window_placement_override("mail", "last")
```

**Layout defaults:**

- **BSP** `after_focused` — the new window takes the split right
  after the focused window, which keeps its frame.
- **Master/Stack** `first` — new window becomes master.
- **Scrolling** `after_focused` — opens next to the focused
  column.
- **Grid** `last` — appending keeps existing cells in place.
- **Monocle** `first` — the new window comes to the front of the
  carousel.

Each layout also has its own global setter (e.g.
`bsp.set_new_window_placement`, `stack.set_new_window_placement`,
`monocle.set_new_window_placement`).

The **track** layout is the exception: it follows
`track.set_new_window` (`own_track` / `focused_track`) plus
`track.set_new_window_position` (`first` default / `last` /
`before_focused` / `after_focused`) instead, and this per-space
placement override does not apply to track spaces.

## Drag & Drop Rearranging

Dragging a tiled window over another window's slot and releasing
swaps the two; dropping anywhere else snaps the window back.

While you drag, KiwiDesk can draw two markers, each just below the
window you are holding:

- **Drop zone** (`drag.set_drop_zone_enabled`, on by default): a
  light wash of the focus border colour
  ([`border.set_focused_color`](#borderset_focused_color)) with a
  thin line of it, over the slot a drop would swap with. While the
  pointer is over the pocket, the drop goes there and only the
  pocket lights.
- **Ghost** (`drag.set_ghost_enabled`, off by default): the plate
  a Space switch slides a window as, without the app icon, over
  the dragged window's slot — where it snaps back, and where the
  displaced window would move. It wears KiwiShelf's Fill while
  [`kiwishelf.set_tint_hub_and_plates`](#kiwishelfset_tint_hub_and_plates)
  is on.

Both take their corners from
[`border.set_corner_style`](#borderset_corner_style), and neither
takes a colour setting of its own.

Over another screen, or another [area](#set_display_areas) of a
split screen, whose Space has no tiled window, the drop zone marks
where the window lands there. A floating Space and a screen
showing a full-screen app draw none.

### drag.set_drop_zone_enabled

**Expects:** `true` or `false` (default `true`).

**Does:** shows or hides the drop zone.

**Example:**

```lua
drag.set_drop_zone_enabled(true)
```

### drag.set_ghost_enabled

**Expects:** `true` or `false` (default `false`; a profile that
already stores `enabled` keeps it).

**Does:** shows or hides the ghost.

**Example:**

```lua
drag.set_ghost_enabled(true)
```

### drag.set_liquid_glass

**Expects:** a boolean (default `true`).

**Does:** draws the ghost's plate as macOS 26 Liquid Glass. Off,
below macOS 26, or while macOS's Reduce transparency is on, the
plate is the system blur material, wearing the Fill flat when it
is tinted, as the Space-switch plates do. The drop zone draws no glass. Settings writes this
through the one **Liquid Glass** switch
([kiwishelf.set_liquid_glass](#kiwishelfset_liquid_glass)).

**Example:**

```lua
drag.set_liquid_glass(false)
```

### Retired drag verbs

These verbs are retired. A call in `init.lua` is reported in
Config Issues, naming what replaces it; over the CLI it fails
with `<verb> was retired — use <replacement>`.

- `drag.set_corner_radius` →
  [`border.set_corner_style`](#borderset_corner_style).

A saved profile's `drag.corner_radius` and each visual's
`border_width` are no longer read.

The markers' own look is retired with nothing to replace it, for
the ghost and the drop zone alike: `drag.set_ghost_border`,
`drag.set_ghost_border_color`, `drag.set_ghost_border_alignment`,
`drag.set_ghost_border_width`, `drag.set_ghost_fill`,
`drag.set_ghost_fill_color` and their `drag.set_drop_zone_*`
twins fail with a message starting `<verb> was retired: the drag
markers' look is fixed`. A saved
setup's values for them, and a palette's or a look's
`drag.ghost.*` and `drag.drop_zone.*` colours, are dropped when
KiwiDesk next reads the file.

## Focus Border

KiwiDesk draws a thin border around the focused window. It is
**on by default** and marks only the focused window;
`border.set_unfocused_enabled` adds one on every other window.
The border is a pure overlay: it never changes where windows
tile (no gap coupling), and the configured width is the
thickness drawn outward into the gap. It is stacked directly
against its window, so popovers, sheets, and other windows the
system places above the target stay above its border.
Overflow piles and monocle show a border only on the visible top
window.

### border.set_enabled

**Expects:** a boolean.

**Does:** turns the focus border on or off (default `true`).

**Example:**

```lua
border.set_enabled(true)
```

### border.set_width

**Expects:** a number (points). Out-of-range values are clamped
to `0.5`–`20`.

**Does:** sets the border width (default `5`). Keep gaps at
least as wide as the border so neighbouring borders do not
touch: each border reaches its width into the gap, so with
unfocused borders on, 5 pt is the widest width at which two of
them fill the 10 pt gap without overlapping.

The drag markers draw lines of a fixed width; they take the corner
style from the border, and the drop zone also its focused colour.

**Example:**

```lua
border.set_width(5)
```

### border.set_focused_color

**Expects:** a hex color string (`"#RRGGBB"` or `"#RRGGBBAA"`).

**Does:** sets the focused window's border color (default
`"#4A9816"`, the Kiwi theme's bright-green focus accent).

**Example:**

```lua
border.set_focused_color("#4A9816")
```

### border.set_unfocused_enabled

**Expects:** a boolean.

**Does:** when `true`, also draws a border on the unfocused
windows (default `false`). Ignored in monocle, where only the
focused window shows. Floating windows — one you floated, or any
window in a space set to the floating layout — get the unfocused
border too.

**Example:**

```lua
border.set_unfocused_enabled(false)
```

### border.set_unfocused_color

**Expects:** a hex color string (`"#RRGGBB"` or `"#RRGGBBAA"`).

**Does:** sets the unfocused windows' border color (default
`"#8E8E93CC"`, a neutral grey at 80% opacity).

**Example:**

```lua
border.set_unfocused_color("#8E8E93CC")
```

### border.set_corner_style

**Expects:** `"rounded"` or `"square"`.

**Does:** `rounded` (default) matches the real macOS window
corner radius, queried per window; `square` draws sharp corners.

The drag ghost and the drop zone take this style too: `rounded`
draws them at the system window radius, `square` with no
rounding.

**Example:**

```lua
border.set_corner_style("rounded")
```

### border.set_glow

**Expects:** a boolean.

**Does:** when `true`, wraps the **focused** border in a soft
colored bloom — a zero-offset blurred halo (default `false`). It
adds no color choice and never touches the unfocused windows:
the bloom is a **brightened** derivative of `focused_color`, so
set only `focused_color` and the glow follows. Its reach
**scales with the border width**, clamped to a legible band, so
a hairline border gets a subtle rim and a thick one a
proportional aura — override it with `set_glow_size` below.

A glowing ring keeps the `draw_order` you chose, `"front"`
included.

The bloom counts as part of the ring's reach: `border.fit_gaps`
sizes for it, and a floating window keeps that much off bars and
screen edges as well as the stroke. A hand-set gap smaller than
that lets the bloom bleed onto the neighbour.

**Example:**

```lua
border.set_glow(true)
```

### border.set_glow_size

**Expects:** a size in points, or `0` for automatic (the
default). A value above the renderable ceiling of 40 clamps
silently, like the other border magnitudes; a negative or
non-numeric argument fails — switching back to automatic takes
an explicit `0`, never a clamp.

**Does:** sets the glow bloom's blur radius. `0` keeps the
width-scaled automatic reach; an explicit size pins the reach
regardless of the border width. The GUI slider offers 1–20 pt
behind an **Auto glow size** toggle; larger values up to 40 stay
a Lua fine-tune. No effect while `glow` is off.

**Example:**

```lua
border.set_glow(true)
border.set_glow_size(8)   -- a fixed, wider bloom
border.set_glow_size(0)   -- back to automatic
```

### border.set_sheen

**Expects:** a number from `-1` to `1` (default `0.5`). A value
outside the range is clamped into it, like the other border
magnitudes; a non-number fails.

**Does:** paints a sheen on the top of the focused border, the
shelf's [highlight](#kiwishelfset_highlight_width) and
[border](#kiwishelfset_border). A positive
value lightens the top toward white, a negative one darkens it
toward black, each fading into the colour, which holds to the
bottom; `0` draws none. `1` moves the top 90% of the way. Only
the lightness moves, so each keeps its own colour; it is a
painted highlight, not glass, so it draws whether or not Liquid
Glass is on, under Reduce transparency, and on any macOS. Below
the top each stroke keeps its colour exactly, so the colour's own
contrast still holds there. The unfocused border never takes it.

Settings shows it as **Sheen**, a slider beneath the **Liquid
Glass** switch on Looks &amp; Animations, reading `+50%`,
`−50%` or **Off**. The Liquid Glass switch does not change it.

**Example:**

```lua
border.set_sheen(-0.3)   -- a slightly darker top
```

### border.set_draw_order

**Expects:** `"behind"` or `"front"`.

**Does:** chooses where the border stacks relative to windows.
`behind` (default) draws it below the window — flicker-free and
hugging the real corner radius, but the window's drop-shadow
falls across its lower reach and the corner meets the window
with a filled seam. `front` draws it above the window — a crisp,
shadowless hairline — but can flicker on windows that repaint
rapidly (Firefox/Zen and other Gecko browsers emit a compositor
reorder on every keystroke). Lua-only, with no GUI control.
Changing it re-draws every border immediately.

**Example:**

```lua
border.set_draw_order("front")
```

### border.fit_gaps

**Expects:** an optional remaining gap in whole points, 0–100
(default 0). An out-of-range value clamps into that range (like
the other border magnitudes); a non-numeric argument fails.

**Does:** sizes the global layout gaps so borders never touch a
neighbour, keeping `remaining` points of whitespace past the
border's reach. Every outer edge becomes `reach + remaining`;
each inner axis becomes `reach + remaining`, or
`2 × reach + remaining` when `unfocused_enabled` is on. With the
glow off, the reach is the configured border width; the
renderer's hidden overlap is behind the window and does not
count. The action normalizes asymmetric global gaps. It is a
one-shot that writes `gap.global` — the remaining gap is command
input, never a persisted setting — and it never runs
automatically. The GUI's **Fit layout gaps → Set Gap Values**
action previews and stages the same calculation.

With `glow` on, the focused ring's reach is the width plus the
glow's resolved blur, rounded up to whole points and added once:
every outer edge and each inner axis grow by it, and an
unfocused ring adds its width alone (it has no bloom). The
Settings action's preview line shows the values before the
press.

**Example:**

```lua
border.set_width(10)
border.fit_gaps()   -- width 10: outer gaps 10, inner gaps 10
                    -- (20 if unfocused borders are on)
border.fit_gaps(6)  -- leave 6 pt after the reach: outer 16,
                    -- inner 16 (26 if unfocused borders are on)
```

## KiwiVision

KiwiVision keeps the focused window clear and dims every screen
around it, the wallpaper included unless `set_clear_wallpaper`
keeps it clear; the menu bar, the Dock and KiwiShelf stay clear.
It is off at every launch.

While macOS's window-sharing picker is open, KiwiVision steps aside,
so its Share This Window buttons are readable.

Its settings are app-wide: they are stored in `gui.json` as the
`kiwivision` group (`dim`, `blur`, `appearance`,
`clear_wallpaper`, `clear_app`, `never_dimmed`, `lenses`), no profile
carries them, and loading a profile never changes them. Their GUI
twin is Settings ▸ **KiwiVision**. The `set_*` verbs below change
the running value only, never `gui.json`; in a Lua-owned setup,
`init.lua` is where they are kept, and the KiwiVision rows are
greyed.

### kiwivision.toggle

**Expects:** nothing, or a lens name.

**Does:** turns KiwiVision on or off. The window kept clear follows
the focus — a click, ⌘-Tab or a Space switch moves it — and a
screen showing a native full-screen window or a presentation stands
the dim down. The KiwiVision line of KiwiHub's
[view picker](#kiwihubshow) does the same, and ⌃⌥V is its default
shortcut.

With a lens name (any case), it turns that lens on — from off, or
from another lens — and turns KiwiVision off when that lens is the
one on. A lens with no apps, or a name no lens has, is refused.

Turning a lens on opens the apps its
[`open_apps`](#kiwivisiondefine_lens) lists that have no window.

A saved profile can leave a lens out through its
[`lens_reach`](#profile-json-format). While that profile is live,
turning the lens on is refused: "Writing does not reach Studio". A
built-in Standard, and a Lua-owned setup, reach every lens. A
profile switch (a load, a screen change or a Desktop binding) into
a profile that leaves out the lens that is on turns KiwiVision off.
A pill on the focused window says "Writing is off: it does not
reach Studio.", and VoiceOver says the same. Switching back
leaves KiwiVision off. Plain KiwiVision, with no lens — Default
in Settings and KiwiHub — stays on across every switch.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+v", function()
    kiwivision.toggle()
end)
KiwiDesk.bind("ctrl+alt+w", function()
    kiwivision.toggle("Writing")
end)
```

### kiwivision.current

**Expects:** nothing.

**Does:** returns `on`; `lens`, the lens that is on (null for plain
KiwiVision or off); `settings`, the plain KiwiVision values under
the `kiwivision` group's keys, without its lenses; and `lenses`,
one entry per lens. An entry carries `lens`, its
[`define_lens`](#kiwivisiondefine_lens) table; `saved`, whether
`gui.json` holds that lens as it is (absent in a Lua-owned setup);
and, where it cannot turn on, `refusal`: `{reason = "no_apps"}`,
or `{reason = "out_of_reach", profile = "Studio"}` for the live
profile that leaves it out. `kiwivision.toggle` returns the same
`on` and `lens`.

:::unreleased
A lens that `gui.json` holds, edited since or not, also carries the
`id` that [`set_reach`](cli.md#commands) takes and `profiles`, the
saved profiles it applies to.
:::

### kiwivision.define_lens

**Expects:** a table: `name` (at most 40 characters, unique
ignoring case), `apps` (bundle ids, or the process name of an app
without one), and optionally `titles`, `keep_focus`, `clear_delay`,
`reminder` and any of `dim`, `blur`, `appearance`,
`clear_wallpaper` and `clear_app`.

A lens table also takes `maximize` and `open_apps`.

**Does:** adds a lens, or replaces the one of its name. While the
lens is on, every window of its apps stays clear beside the focused
one. `titles` maps an app to text its window titles contain: only
those of its windows stay clear, and only windows KiwiDesk manages,
whose titles it can read.

With `keep_focus` on (the default), [`focus`](#focus) and
[`swap`](#swap) — from a key, the CLI or Lua — and a
[scroll gesture](#scroll-focus-and-space-step) skip every window the lens leaves
out, in every layout: other apps' windows — never-dimmed ones
included — and a member's windows its `titles` do not match. A
click, the bars and hover focus skip nothing.

With `keep_focus` on, a window the lens leaves out that still
takes the focus — through ⌘-Tab, the Dock, a notification, a bar
item or the window switcher — stays under the haze for
`clear_delay` seconds (default 2; 0 clears it at once) with a pill
centred on it, then clears. A click
on the window clears it at once; typing does not. The pill shows
`reminder`, or "🥝 Keep the vision juicy 🥝" where it is blank, and
VoiceOver reads it once. Never-dimmed apps, KiwiDesk's own windows,
overlays such as a launcher palette, and a dialog of the window
that was clear never wait.

`open_apps` lists the apps, from `apps`, that KiwiDesk opens when
you turn the lens on and they have no window open — one minimized
or on another Desktop counts as open. They open in the background,
and none of their windows takes the focus or switches Space, save
one: where none of the lens's apps had a window, the first of
their windows to arrive takes the focus, if a screen shows it and
you have not moved the focus, clicked or turned the lens off since.
An app that brings itself to the front anyway hands the focus back
once, as with [`open_in_background`](#open_in_background). A member
matched by `titles`, or named by its process name, never opens.
When no app of the lens is open and none opens, a pill says
so, or names the app KiwiDesk could not find. Turning a lens on
from `init.lua` opens nothing.

A setting the lens leaves out follows the
plain KiwiVision one, and never-dimmed apps stay clear under every
lens. Like the `set_*` verbs, it changes the running lenses only;
`init.lua` defines them on every load. A lens defined here lasts
until a config reload or restart and is not listed on Settings ▸
KiwiVision; a lens made there is stored in `gui.json` and saved
with Save, and `define_lens` never writes there.

:::unreleased
[`keep_settings`](cli.md#raw-ipc-protocol) stores the running lenses
in `gui.json`, as one list. It refuses the list while a lens sets
`fade_duration` or `fade_curve`.
:::

A `define_lens` or `delete_lens` line counts as a setting, as a
`set_*` verb does: on first launch KiwiDesk writes no `gui.json`
over an `init.lua` that has one, and moving the setup to Settings
comments the line out and stores the lens in `gui.json`, without
the fade keys below.

A lens made in Settings sets no fade of its own: its **Dim and
blur** card holds Dim and Blur alone, and the lens follows
[`set_fade_duration`](#kiwivisionset_fade_duration) and
[`set_fade_curve`](#kiwivisionset_fade_curve). The update clears
`fade_duration` and `fade_curve` from every lens stored in
`gui.json`, and from a backup's lenses when it is restored
([#3246](https://github.com/KiwiCanopy/KiwiDesk/issues/3246)); a
`define_lens` table still sets both, and `init.lua` is never
rewritten. Moving a Lua-owned setup to Settings stores its lenses
without the two keys, and a lens Settings saves drops a fade a
session `define_lens` gave it.

**Example:**

```lua
kiwivision.define_lens({
    name = "Writing",
    apps = { "com.apple.Notes", "com.apple.Safari" },
    titles = { ["com.apple.safari"] = { "Docs" } },
    clear_delay = 3,
    reminder = "Back to the draft",
    dim = 80,
})
```

### kiwivision.delete_lens

**Expects:** a lens name.

**Does:** removes the lens for this session; KiwiVision turns off
if it was the one on.

:::unreleased
Keeping the lenses with
[`keep_settings`](cli.md#raw-ipc-protocol) afterwards deletes it from
`gui.json` too, with its **Applies to** choices.
:::

### kiwivision.rename_lens

:::unreleased
**Expects:** a saved lens's name and its new name.

**Does:** renames the lens in `gui.json` at once, with the shortcuts
that toggle it and the profiles it applies to; other unsaved changes to
the lens stay unsaved. It returns a table whose `rule_profiles` lists
the profiles whose shortcuts or reach changed.

It refuses a name another lens has or one over 40 characters, a lens
that is only defined for this session, a config `init.lua` owns, and
while Settings has unsaved changes. It also refuses while a newer
KiwiDesk wrote `gui.json` or any profile, since it cannot rename the
lens there.

**Example:**

```lua
KiwiDesk.kiwivision.rename_lens("Writing", "Draft")
```
:::

### kiwivision.set_dim

**Expects:** a percentage, 0–100. Default 60.

**Does:** sets how far KiwiVision darkens everything but the
focused window. 0 leaves only the blur, or nothing while the blur
is off.

### kiwivision.set_blur

**Expects:** `true` or `false`. Default `true`.

**Does:** blurs what KiwiVision dims, beneath the dim, with
Liquid Glass (a plain blur on macOS 14 and 15).
With Reduce transparency on in macOS, the blur stands down and the
dim stays.

### kiwivision.set_fade_duration

**Expects:** milliseconds, 0–1000. Default 400.

**Does:** sets how long the window focus leaves takes to dim and
blur; the window you focus clears at once. 0 makes the change
instant, as Reduce Motion in macOS does. A Space switch is always
instant. Stored as `fade_duration` in the `kiwivision` group, and a
lens table takes it too.

A window that stays clear around a [pocket window](#pocket) fades
only once it stops being clear.

No Settings row sets it alone: the speed preset writes it with the
other lengths ([Animation Cascade](#animation-cascade)), and
**Fade curve** stays in Settings.

### kiwivision.set_fade_curve

**Expects:** `"ease_out"`, `"ease_in_out"`, `"ease_in"` or
`"linear"`. Default `"ease_out"`.

**Does:** sets how that fade is paced: `"ease_out"` dims fastest at
the start, `"ease_in"` slowest, `"linear"` evenly. Stored as
`fade_curve` in the `kiwivision` group, and a lens table takes it
too.

### kiwivision.set_appearance

**Expects:** `"unchanged"`, `"opposite"`, `"dark"` or `"light"`.
Default `"unchanged"`.

**Does:** switches macOS to dark or light while KiwiVision is on —
`"opposite"` to whichever it is not showing —
and back when it turns off — only if the system was showing the
other one, and not if you changed the appearance yourself in the
meantime. If KiwiDesk quits or crashes while it is on, the next
start switches back. Automatic (light by day, dark at night) is
turned back on where it was on.

### kiwivision.set_clear_wallpaper

**Expects:** `true` or `false`. Default `false`.

**Does:** leaves the wallpaper clear, so KiwiVision dims and blurs
only the windows behind the focused one; the gaps between them stay
clear too. A window another app opens or moves joins the haze when
the next layout pass settles.

### kiwivision.set_clear_app

**Expects:** `true` or `false`. Default `false`.

**Does:** keeps every window of the focused app clear, not only the
focused one — the part of each you can see; where another app's
window covers it, that window stays dimmed. Focus a window of
another app and its windows become the clear ones.

### kiwivision.set_maximize

**Expects:** `"off"`, `"full"`, `"height"` or `"width"`. Default
`"off"`.

**Does:** while KiwiVision is on, the focused tiled window fills
its screen (`"full"`), or the screen's height or width at the share
and anchor [`maximize.set_share`](#maximizeset_share) and
[`maximize.set_anchor`](#maximizeset_anchor) store for that
screen's shape (`"height"`, `"width"`). Every other window keeps
its slot. Focus another tiled window — a key, a click, ⌘-Tab or
[hover focus](#mouseset_hover_focus) — and that window
takes the fill; on two screens only the window holding the focus
fills, and a Space switch keeps it. Turning KiwiVision off puts
every window back. A Monocle Space and a floating window keep their
size, and while a floating window holds the focus the tiled window
focused last keeps the fill. A [`toggle_maximized`](#toggle_maximized)
press of another shape wins while it stands, and its end hands the
fill back; a press of the shape KiwiVision fills, and
[`resize`](#resize), are refused while the fill stands, and a
mouse resize snaps back. Stored as `maximize` in the
`kiwivision` group, absent while `"off"`, and a lens table takes it
too.

### kiwivision.set_never_dimmed

**Expects:** a list of apps, as a table or as separate strings —
each a bundle id, or the process name of an app without one, such
as `"sketchybar"`. Nothing clears the list.

**Does:** keeps every window of these apps clear, focused or not —
the part you can see. A window drawn beneath all others, such as
SketchyBar's bar, shows through the haze. Settings ▸ KiwiVision ▸
**Never dimmed** edits the same list.

**Example:**

```lua
kiwivision.set_dim(30)
kiwivision.set_blur(false)
kiwivision.set_appearance("dark")
kiwivision.set_clear_wallpaper(true)
kiwivision.set_clear_app(true)
kiwivision.set_never_dimmed({ "sketchybar", "com.apple.Music" })
```

## Looks

A look is the bars' styling, Liquid Glass, the focus border's
shape, the global gaps and the colors they wear, as on Settings ▸
Looks & Animations; a look you saved carries the animations too. These verbs reach the same library
from Lua, the CLI and an AI app. The global `look` table holds
them; an `init.lua` that assigns its own global `look` replaces
it for that config.

### look.list

**Expects:** nothing.

**Does:** returns `looks`, every look by `name`, the bundled ones
first, each with `bundled` and, where it is worn, `worn`:
`"applied"`, or `"other_colors"` when its styling is worn with
other colors.

### look.current

**Expects:** nothing.

**Does:** returns the worn look's `style` and `colors` by path,
`setters` naming the command that sets each path, the live
`profile` (null when none is saved), `follows_shared_look`, and the
profiles wearing the shared look (`followers`, empty when the
screen does not). A setter takes its own argument
form, which `help` gives — `set_gap_global` reads its table
differently from the stored `gap.global`, and a bar's `set_edge`
clears its per-screen edges, which a look keeps.

It also returns the worn look's `name`, and `worn` as
[`look.list`](#looklist) gives it. A look worn whole wins over one
worn in other colors. Where several match alike, the one whose stored
wallpaper matches the live settings' wins, or one without a wallpaper
if the settings have none, then the first in the list. A wallpaper
changed outside KiwiDesk isn't noticed. Both are null where no
bundled or saved look matches.

### look.apply

**Expects:** a look's name.

**Does:** wears that look on screen and writes no file; a saved
look carries its animations, a bundled one none. `save_profile`
stores it, in the shared look where the profile wears it; over the
CLI or an AI app, [`keep_settings`](cli.md#raw-ipc-protocol) keeps
it instead.

:::unreleased
A second argument, `true`, keeps the colors on screen and takes the
rest of the look: `look.apply("Glass", true)`.
:::

### look.save

**Expects:** a new name.

**Does:** saves the look on screen to your library. A name a
bundled or saved look already has is refused; to replace a saved
look, delete it first.

### look.delete

**Expects:** a saved look's name.

**Does:** deletes it. A bundled look cannot be deleted.

:::unreleased
### look.rename

**Expects:** a saved look's name and a new one.

**Does:** renames it. A bundled look cannot be renamed, and a name a
bundled or saved look already has is refused.
:::

### look.show_picker

**Expects:** nothing.

**Does:** opens the **look picker** over the focused screen, a
card for every bundled and saved look, or closes it when it is
open. Over the CLI it is `kiwidesk look.show_picker`. It is bound
to `⌃⌥⇧L` by default, listed under Shortcuts ▸ Built-in ▸ Show &
hide ▸ KiwiDesk as **Show look picker**.

Your saved looks come before the bundled ones, newest first. A
saved look that sets a wallpaper says so under its name while you
are not wearing it.

- **←** **→** move the selection and change nothing on the desk;
  a fresh press wraps at either end, a held key stops there.
- **Return**, or a click on the card, wears the selected look for
  good: on screen and in the live profile's file, the windows
  placed at once. With no profile live it lasts the session.
  **Return** on the look already worn closes the picker.
- A click on a look at the side selects it.

- **Option-Return**, or **Wear with Wallpaper** under a bundled look,
  wears it and sets the look's own picture as your wallpaper, drawn
  afresh on each press. No look is saved for it.

- **Esc**, **⌘W**, `⌃⌥⇧L`, VoiceOver's escape, a click outside the
  cards, or another app taking the keyboard closes the picker;
  closing never undoes a look it wore.
- When the worn look matches no look in the library, it comes
  first as **Current**, and **⌘S** saves it under a quick name, a
  fruit for its focus colour and the date ("Kiwi · Nov 24"). The
  name opens for a rename: **Return** renames, **Esc** keeps the
  quick name.

Under KiwiDesk's Reduce Motion the picker cross-fades away after a
wear instead of playing its reveal.

**Example:**

```lua
look.apply("Glass")
border.set_width(4)
look.save("Glass, thin border")
```

:::unreleased
## Palettes

A palette is the colors alone, as on Settings ▸ Looks & Animations ▸
Colors. The global `palette` table holds these verbs, under the same
terms as `look`.

### palette.list

**Expects:** nothing.

**Does:** returns `palettes`, every palette by `name`, the bundled
ones first, each with `bundled` and, where the screen shows every
color it sets, `worn` as `"applied"`. Several can be worn at once.

### palette.apply

**Expects:** a palette's name.

**Does:** paints its colors on screen and writes no file, as
[`look.apply`](#lookapply) does; the look's shape and its wallpaper
stay.

### palette.save

**Expects:** a new name.

**Does:** saves the colors on screen to your palettes. A name a
bundled or saved palette already has is refused.

### palette.rename

**Expects:** a saved palette's name and a new one.

**Does:** renames it. A bundled palette cannot be renamed, and a
taken name is refused.

### palette.delete

**Expects:** a saved palette's name.

**Does:** deletes it. A bundled palette cannot be deleted.
:::

## Mouse Resizing

Resizing a tiled window with the mouse adjusts the layout the same
way the `resize` command does, applied when you release: neighbors
give or take the difference. What changes depends on the layout —
Master/Stack maps a drag along the split to the master ratio, BSP
steers its split ratio toward the dragged side, Scrolling adjusts
the slot size. Axes a layout has no parameter for (monocle,
and a master zone lined up along the split — see
[Accepted limitations](accepted-limitations.md)) animate back into
place. Floating windows resize freely.

In Master/Stack a drag along the zone's own axis — a stack
window's height beside a left or right stack, its width beside a
top or bottom one — moves the dragged window's share of its zone,
as `resize` does.

Only edges **shared with a neighbor** trade area — pulling a
window's outer, screen-side edge has nobody to trade with and
snaps back.

The exception is a shrink along a Stack zone, a Track track, an
auto-sized Grid's full last track or a BSP chain: dragging the outer
edge inward answers as [`resize`](#resize) does (#2970). Dragging it
outward still snaps back, and so does a window alone in its zone with
none waiting, or a master zone lined up along the split.

In Scrolling one slot size serves the whole row, so any edge of a
column resizes it, including the outer edge of
the first or last column.

:::unreleased
For a window that shares its column, a drag mostly across the scroll
direction changes its share of the column instead.
:::

The layout follows the size the window actually reached when you
release. If you flick faster than a slow app resizes its window
and release mid-motion, only the distance the window managed to
follow is applied.

### set_mouse_resize

**Expects:** `"layout"` (default) or `"snap_back"`.

**Does:** sets whether mouse resizes apply the new layout
(`"layout"`) or always revert (`"snap_back"`).

**Example:**

```lua
KiwiDesk.set_mouse_resize("snap_back")
```

## Mouse Behaviour

### mouse.set_follows_focus

**Expects:** a boolean (default `false`).

**Does:** when `true`, a focus change warps the mouse pointer to
the center of the newly-focused window. The pointer never moves
while a mouse button is held down or when it is already inside
the focused window, nor for a [scroll gesture](#scroll-focus-and-space-step).
While KiwiDesk performs its own z-order
maintenance raises the warp is held, and it fires once they
settle, for the window focus finally landed on. When focus lands
on a window in an inactive space (cmd+tab into a stashed window),
the warp waits until KiwiDesk follows focus and pulls that space
forward. Clicking an app-bar item warps too.

A Space switch onto another screen moves the pointer even with
the setting off ([`focus_space`](#focus_space)); the setting
governs focus changes within a screen.

Also togglable in the Settings app under **Mouse & Trackpad**.

**Example:**

```lua
mouse.set_follows_focus(true)
```

### mouse.set_hover_focus

**Expects:** a boolean (default `false`).

**Does:** when `true`, the window the mouse pointer comes to rest
on takes the focus and comes to the front, as a click on it
would. The pointer has to move and then rest for 200 ms; a focus
change made while it rests, or during those 200 ms, is never taken
back. Nothing happens while a mouse button is held, within a
second of a Desktop switch, over a full-screen window, or where
something other than a managed window is in front under the
pointer: a menu, the Dock, a bar, a panel. KiwiDesk's Settings
window is focused like any other; its dialogs are not. A window
whose focus would move the layout —
a scrolling row that would pan, a parked monocle window — is not
focused. A window on another screen makes that screen's Space
the active one. The pointer is never warped by it, so it works
beside [`mouse.set_follows_focus`](#mouseset_follows_focus).

A click made before those 200 ms run out cancels the rest: the
pointer has to move again before hover focus fires.

Also togglable in the Settings app under **Mouse & Trackpad**.

**Example:**

```lua
mouse.set_hover_focus(true)
```


### mouse.set_hover_focus_delay

**Expects:** milliseconds, `0` or more (default `200`).

**Does:** sets how long the pointer has to rest before
[`mouse.set_hover_focus`](#mouseset_hover_focus) focuses the
window under it. `0` focuses as soon as the pointer stops moving;
a longer delay keeps a window you cross on the way to another from
taking the focus. Settings offers it under
Mouse & Trackpad, up to 2000 ms.

**Example:**

```lua
mouse.set_hover_focus_delay(80)
```


## Gestures

A gesture binding is an input — what the hand does on the mouse
or the trackpad — held with keys, bound to an action. One input
may be bound several times with different keys, and the keys must
be exactly the ones bound: ⌃⌥⌘ + scroll is not ⌃⌥ + scroll.
[`gesture.bind`](#gesturebind) and
[`gesture.unbind`](#gestureunbind) write the bindings. In the
Settings app they are the rows of the **Mouse** and **Trackpad**
cards under **Mouse & Trackpad**, where an input that
does nothing yet ([Gesture inputs](#gesture-inputs)) has no row.
Each row's **Applies to** picks the profiles it reaches, as a
[shortcut row's](user-guide.md#shortcut-layers) does; each pick is
written to the base or a profile's own bindings
([Gesture storage](#gesture-storage)).

Gesture bindings belong to a keybinding layer, as keys do, and
only the active layer's fire. A gesture the active layer does not
bind does nothing: switching to a layer that binds no gestures
turns every gesture off while it is active, the defaults included,
which belong to `default` ([Gestures](user-guide.md#gestures)).
Only a layer `KiwiDesk.define_layer` or the Settings app defines
can be switched to.

### Gesture inputs

| Input | What the hand does | Binds |
|---|---|---|
| `drag` | Moves the pointer with the button held | `move` or `resize` |
| `hover_move` | Moves the pointer with no button held | `move` or `resize` |
| `click`, `right_click` | A click, a secondary click | Lua |
| `wheel_click` | Presses the wheel (button 2) | Lua |
| `side_buttons` | Presses Back or Forward (buttons 3 and 4) | `focus`, `space` or another family named below it, or a table of `back` and `forward` |
| `wheel` | Scrolls with no finger phase, up or down: a notched mouse wheel | `walk` or `space`, or a table of `up` and `down` |
| `wheel_x` | Scrolls sideways with no finger phase: a tilt or thumb wheel | `walk` or `space`, or a table of `left` and `right` |
| `swipe2` | Scrolls with a finger phase: a two-finger swipe on a trackpad or a Magic Mouse | any family but `layout`, or a table of `up`, `down`, `left` and `right` and of the axes `left_right` and `up_down` |
| `swipe3`, `swipe4`, `swipe5` | Swipes three, four or five fingers on a trackpad | any family but `layout`, or a table of the four directions and the two axes |
| `tap2`, `tap3`, `tap4`, `tap5` | Taps two, three, four or five fingers | Lua |
| `rotate` | Rotates two fingers | `layout`, or a table of `clockwise` and `counter_clockwise` |
| `spread`, `pinch_together`, `force_click` | Moves fingers apart, closes them, presses a Force Click | Lua |
| `spread4`, `pinch_together4` | Moves four fingers apart, or closes them | Lua |

`tap2` and `force_click` keep their bindings but do nothing yet.
A scroll with no finger
phase reaches the `wheel` or the `wheel_x` binding of its keys by
the axis its first movement takes most.

A bound press of a button — a click, the wheel click, Back or
Forward with its keys — goes to its binding alone: the app under
the pointer gets neither the press nor its release. A press no
binding takes reaches the app as it is. On `side_buttons`, `back`
is the previous Space for `space`, on the active Space's screen,
and the window on the left for `focus`, and Natural scrolling
never turns it. A side button bound with no keys goes back or
forward in no app, browsers included. Where a mouse's own app,
such as Logi Options+, remaps a button, KiwiDesk sees what that
app sends. A bound button, like a grab, needs only the
Accessibility permission, never Input Monitoring.

A `spread`, `pinch_together` or `rotate` begun with the keys of
its binding goes to that binding alone, each input firing once per
gesture: the app under the pointer gets none of it, so ⌃⌥ + pinch
never zooms Preview while a slot holds ⌃⌥. A spread and a pinch
together are one gesture until it ends, so with only one of them
bound the other, with the same keys, reaches neither the binding
nor the app. The same gesture with other keys, or none, reaches
the app as it is.

`rotate` has two directions, `clockwise` and `counter_clockwise`,
and takes the `layout` family: clockwise is the next layout and
counter-clockwise the previous, as [`cycle_mode`](#cycle_mode) and
`cycle_mode("prev")` do. A table of the two directions gives each
its own action. A rotation fires once per gesture, the way its
fingers first turn.

`spread4` and `pinch_together4` take the four-finger pinch and
spread the same way, so macOS shows neither Apps nor the desktop.
A `swipe3` or `swipe4` binding takes its swipe from macOS on the
axes it binds, so its keys held keep Spaces and Mission Control
still, while the touch reader runs. Where it has no finger count,
a swipe with those keys is taken for any finger count bound on that
axis. `swipe5` is taken alike, unmeasured.

A multi-finger swipe takes its step once the fingers travel 12% of
the trackpad along its direction, or, as macOS takes a quick
flick, at the release when they travelled 5% and were still moving
at 40% of the pad per second.

The keys are modifiers joined by `+` — `control` (`ctrl`),
`option` (`opt`, `alt`), `shift`, `command` (`cmd`) and `hyper`,
the Hyper key `set_hyper_key` sets — and `""` holds none. A tap,
`wheel_click` and `side_buttons` may hold none; every other input
needs at least one, so a plain click stays the app's. `wheel`,
`wheel_x` and `swipe2` need two or more, or `hyper` alone or with
others; `wheel` and `wheel_x` refuse `shift`, which macOS turns
into a sideways scroll. Keys holding `hyper` bind while no Hyper
key is set, and do nothing until one is.

### Gesture actions

A binding does one of four things:

- **Lua**, on an input with no direction: a click, a tap, a pinch.
- **A family**, on an input with directions: the motion's
  direction is its argument, so one binding covers every
  direction. Which input takes which family is in the table
  above.
- **A grab**, `move` or `resize`, on `drag` and `hover_move` only,
  which bind nothing else.
- **A table of directions**, each mapped to Lua, on an input with
  directions; a direction the table leaves out does nothing. A
  direction is the way the fingers or the wheel move, whatever
  [Natural scrolling](#scroll_gestureset_natural_scrolling) says:
  `up` is fingers up. On a scroll it runs once per motion, and
  again only after the scroll pauses or turns; on a multi-finger
  swipe, once per swipe. On a swipe the table may also name an
  axis, `left_right` or `up_down`, with a family, which covers
  that axis's two directions and runs as the whole family does,
  Natural scrolling and long swipes included:
  `{ left_right = "space", up = "kiwihub.show(\"windows\")" }`.
  A family name under a direction is Lua, and Lua under an axis is
  refused. A direction's Lua stays Lua even where it spells a
  family's step, so it never flips with Natural scrolling.

The families:

| Family | One step |
|---|---|
| `focus` | Moves focus that way, as the [scroll focus step](#scroll-focus-and-space-step) does: on a Scrolling row the row slides with the fingers, and Monocle steps to the next or previous window |
| `walk` | Focuses the next or previous window: along the row on Scrolling and Monocle, in the Space's window order elsewhere; one step is [`focus_space_window`](#focus_space_window) |
| `swap` | [`swap`](#swap) with the window that way |
| `display` | [`focus_display`](#focus_display_last--focus_display) that way |
| `track` | [`move_to_track`](#move_to_track): fingers moving left or up go to the previous track, column or row |
| `layout` | [`cycle_mode`](#cycle_mode): clockwise the next layout, counter-clockwise the previous; `rotate`'s only family |
| `space` | The next or previous Space: on a multi-finger swipe, fingers moving left or up show the next one, as a macOS Desktop swipe does; on a scroll, the [Space step](#scroll-focus-and-space-step) |

The `lineup` family steps the lineups as `space` steps the Spaces,
one [`focus_lineup_next`](#focus_lineup--focus_lineup_next--focus_lineup_previous--focus_lineup_last)
or `focus_lineup_previous` per swipe or press: fingers moving left
or up show the next one. It is offered on `swipe2`, the
multi-finger swipes and the side buttons, where Forward shows the
next.

On `swipe2`, `wheel` and `wheel_x`, `focus`, `walk` and `space`
act on the screen under the pointer; on a multi-finger swipe they
act on the active Space, and `swap`, `display` and `track` act on
the focused window everywhere. Each family takes one step per
swipe or wheel notch, and its direction follows
[Natural scrolling](#scroll_gestureset_natural_scrolling), save
`layout`'s, which follows the rotation alone. On `swipe2`,
`focus` and `walk` also take a step per
[step length](#scroll_gestureset_step_length) with
[long swipes](#scroll_gestureset_long_swipes) on.

:::unreleased
On a Scrolling Space, a `swipe2` bound to `focus` or `walk` takes no
steps: the row follows the fingers
([Scroll focus and Space step](#scroll-focus-and-space-step)).
:::

`move` moves the window under the pointer, as a drag by its title
bar does: a tiled window swaps with the one under the pointer at
the drop, a floating window takes the new frame, and a drop on
another screen or on the Space Bar moves it there. `resize`
resizes it: a grab in the middle third of an edge moves that edge,
and anywhere else the nearest corner. A tiled window's resize
changes its layout's split, as dragging its edge does. On `drag`
the keys count only at the press, and the grab goes on to the
release whatever the keys do; on `hover_move`, holding the keys
and moving the pointer moves or resizes the window under it, and
letting a key go, or clicking, ends it. A press over anything but
a window KiwiDesk can move there — the Dock, the menu bar, a bar,
a window in full screen — does nothing, and the app under the
pointer does not get the click. A grab needs only the
Accessibility permission, never Input Monitoring. One modifier is
accepted on a grab, and that key's own click — ⌃-click, ⌘-drag — is
then the grab's. Every `drag` and `hover_move` binding fires on its
own keys, so `move` and `resize` may each be bound under several. A
`hover_move` or a `click` may not share a `drag`'s keys:
`gesture.bind` refuses one, and one a file already holds does
nothing.

A trackpad gesture macOS answers itself, set in System Settings ▸
Trackpad, does nothing here where KiwiDesk cannot take it from
macOS: a three-finger tap set to Look up, a swipe along an axis set
to swipe between pages, and any three-finger swipe while
three-finger drag is on. KiwiDesk reads those settings each time a
gesture lands. Reading the trackpad's taps and multi-finger swipes
needs no permission; where macOS no longer offers the private
framework KiwiDesk reads them through, those bindings do nothing,
and `swipe2`, the wheels and the grabs keep working.

Out of the box these are bound:

| Input | Keys | Action |
|---|---|---|
| `tap4` | none | Turn KiwiVision on or off ([`kiwivision.toggle`](#kiwivisiontoggle)) |
| `tap3` | none | Go to the last Space, toggling between two ([`focus_space_last`](#focus_space_last)) |
| `drag` | ⌃⌥ | `move` |
| `drag` | ⌃⌥⇧ | `resize` |
| `swipe2` | ⌃⌥ | `focus` |
| `wheel` | ⌃⌥ | `walk` |
| `wheel_x` | ⌃⌥ | `space` |
| `swipe2` | ⌃⌥⌘ | `space` |
| `swipe3` | ⌃⌥ | `left_right` `space`, `up` KiwiHub's Spaces side, `down` nothing |
| `swipe4` | ⌃⌥ | `display` |
| `rotate` | ⌃⌥ | `layout` |
| `spread` | ⌃⌥ | Toggle maximized ([`toggle_maximized`](#toggle_maximized)) |
| `pinch_together` | ⌃⌥ | Toggle floating ([`toggle_floating`](#toggle_floating)) |
| `pinch_together4` | ⌃⌥ | The window switcher |

:::unreleased
`swipe3` on ⌃⌥ opens the Space overview on `up`
([`space_overview.show`](#space_overviewshow)) and KiwiHub's Spaces
side on `down`. While the Space overview is open, the swipe down
closes it and opens nothing; while KiwiHub is open, the swipe up does
the same.
:::

⌃⌥ pinch together toggles floating. A pinch row set to another
action keeps it.

`hover_move`, the clicks and the side buttons are unbound. In a
setup the Settings app manages, with Settings ▸ Shortcuts ▸
**Shortcuts use** on ✦, every default above on ⌃⌥ sits on ✦
instead, keeping ⇧ and ⌘ (✦⇧ drag resizes, ✦⌘ swipes step the
Spaces), and the switch moves a gesture set on ⌃⌥ in Settings with
it, as it moves the keyboard shortcuts
([#3444](https://github.com/KiwiCanopy/KiwiDesk/issues/3444)). A
`gesture.bind` in `init.lua` binds over the ⌃⌥ defaults and stays as
written.

### Scroll focus and Space step

Hold **⌃⌥** (the default; **Mouse & Trackpad** or
[`gesture.bind`](#gesturebind) changes it) and scroll — a
two-finger swipe on a trackpad or the mouse wheel, along either
axis — and focus moves one window on the Space shown on the
screen under the pointer, menu bar and Dock included. That Space
becomes the active one. The pointer does not move, even with
`mouse.follows_focus` on.

- **Scrolling:** focus moves along the row through the same step
  as [`focus`](#focus) in the row's direction, with the ordinary
  focus animation and border, wrapping at the ends as the focus
  keys do.

  :::unreleased
  A two-finger swipe along either axis moves the row itself, with
  the fingers, and
  focus moves once they lift: to the window whose resting place is
  nearest, or at least one further after a quick flick. A flick off
  the window at either end wraps where
  [`set_focus_wrap`](#set_focus_wrap) allows it; slow travel does
  not. At an edge a window cannot slide past (another screen beyond
  it, or the top of a vertical row), the arriving window comes to the front, and takes the
  keyboard, as it reaches the current one, unless it would cover
  more than 55 % of it. Swiping back to the start leaves the focus
  where it was. The wheel, and a row with nowhere to go, step as
  above. Where the row follows the fingers, a swipe takes no steps:
  what this section says about a swipe's steps, long swipes and
  step length does not apply to it.

  Under the `follow` anchor, where the row stops at its end with
  several windows in view, travel on against that end moves the
  focus one window for each half window's distance, and turning
  back drops it.
  :::
- **Monocle:** it steps through the windows, wrapping the same
  way: right or down to the next, left or up to the previous.

On BSP, Stack, Grid, Track and Floating, a swipe — a scroll with
a finger phase, on a trackpad or a Magic Mouse — moves focus the
way the fingers go, through the same step as [`focus`](#focus):
fingers left focus the window on the left. A vertical wheel
notch steps to the next or previous
window in the Space's window order, floating windows included,
wrapping at the ends. On every layout each step of a swipe goes
along the axis its own travel leads, so with
[long swipes](#scroll_gestureset_long_swipes) right, right, down
is one movement. With
[Natural scrolling](#scroll_gestureset_natural_scrolling) off for
that input, every direction reverses, the Scrolling row's
included.

These are the `swipe2` binding's `focus` family and the `wheel`
binding's `walk`, which any other keys may hold too
([Gesture actions](#gesture-actions)). Under ⌃⌥ a sideways
wheel scroll — a tilt or thumb wheel — steps Spaces instead: the
default `wheel_x` binding is the `space` family.

The gesture never leaves its screen: under
[`set_focus_wrap("all_screens")`](#set_focus_wrap) it wraps there
as `"this_screen"` does.

A swipe on a trackpad or Magic Mouse moves one window, and a
notch of a mouse wheel moves one — a fast roll or a
free-spinning wheel moves one for the whole burst, and each notch
counts again once the wheel pauses between notches; the glide
after the fingers lift never counts. Where there is no window to
move to, the focused window's border bumps toward the step. With
[long swipes](#scroll_gestureset_long_swipes) on, a swipe moves
more than one window as it travels. The direction follows
[Natural scrolling](#scroll_gestureset_natural_scrolling), per
input.

With long swipes on, each window on a trackpad, the first
included, costs a [step length](#scroll_gestureset_step_length)
of finger travel on the pad, in mm, whatever the swipe's speed;
macOS's Scrolling speed does not change it. The travel is net:
fingers moving back take it off again, so rocking or rolling
them on the spot moves nothing. Where KiwiDesk reads
no finger travel — no three- to five-finger tap or swipe is
bound, the trackpad reports no size, or the swipe is on a Magic
Mouse — the first window comes
after 24 pt of scroll and every 6 pt after it counts as 1 mm.

Hold **⌃⌥⌘** (the default; **Mouse & Trackpad** or
[`gesture.bind`](#gesturebind) changes it) and scroll to switch to
the next or previous Space on the screen under the pointer, in
that screen's Space order — the Space Bar's, empty Spaces
included. A swipe steps one Space, and so does a notch of a
mouse wheel; a fast roll or a free-spinning wheel steps one for the
whole burst, and each notch counts again once the wheel pauses
between notches. The pointer does not move.

By default ⌃⌥⌘ steps Spaces on a swipe, a trackpad's or a Magic
Mouse's; a mouse steps them with ⌃⌥ and its sideways wheel, and
⌃⌥⌘ with a mouse wheel binds nothing. A mouse without a sideways
wheel has no default way, since ⇧ held with the wheel stays a
vertical scroll that no `wheel` binding takes; bind one in
[Gesture actions](#gesture-actions).

Past the first or last Space it wraps or stops as
[`focus_space_next`](#focus_space_previous--focus_space_next)
does; where it stops, the focused window's border, if the shown
Space has one, bumps toward the step.

The direction follows
[Natural scrolling](#scroll_gestureset_natural_scrolling), as
the window step's does.

While a scroll binding's keys are held, KiwiDesk takes the scroll
on every Space, so the window under the pointer does not scroll; a
scroll that began before the keys went down stays the window's.
It needs only the Accessibility permission, never Input
Monitoring.

Under a set of keys, KiwiDesk takes only the scrolls a binding of
those keys answers: a swipe where `swipe2` is bound, a wheel burst
whose first notch runs up or down where `wheel` is, and one whose
first notch runs sideways where `wheel_x` is. Any other scroll
under those keys reaches the window under the pointer.

### Gesture storage

The bindings are stored as gesture maps in `gui.json`'s `gesture`
object, the base every profile starts with, laid over the defaults
above. A profile file may carry a `gesture` object of the same
shape, which outranks the base key by key. In a map, a key is the
input, then `:` and its keys by their full names in the order
`hyper+control+option+shift+command` (`"wheel:control+option"`,
`"wheel:hyper"`), or the input alone where it holds none. A key the
map leaves out inherits, and `null` turns it off, a default
included. A binding
stores Lua under `lua`, with the shortcut row's optional `kind`,
`desc`, `group` and `symbol`; a family under `family`; a grab
under `grab`; and a table of directions under `split`, each
direction holding a Lua binding and each axis (`left_right`,
`up_down`) a family:

```json
{
  "tap3": null,
  "tap5": { "lua": "KiwiDesk.cycle_mode()", "kind": "custom" },
  "swipe5:control+option": { "family": "focus" },
  "hover_move:control+command": { "grab": "move" },
  "swipe3:control+option": {
    "split": {
      "left_right": { "family": "space" },
      "up": { "lua": "kiwihub.show(\"windows\")" }
    }
  },
  "wheel:control+option+command": {
    "split": { "up": { "lua": "KiwiDesk.focus_space_back()" } }
  }
}
```

Any of these makes the file unreadable: a key spelled any other way
— an alias such as `ctrl`, the keys in another order, a `:` with no
keys after it; an unknown input, modifier, family, grab or
direction; a body naming no action, or two; a body carrying a field
its action does not take; an empty table of directions; and a
table spelled other than its one form — a direction under an axis
that holds a family, or both axes on one family, which is that
family whole. A
binding [`gesture.bind`](#gesturebind) would refuse is kept and
does nothing.

The `gesture` object holds one such map per keybinding layer,
keyed by the layer's name, in `gui.json` and in a profile file
alike. The `default` layer's map lies over the defaults; every
other layer's binds only what it names. Renaming a layer in the
Settings app carries its map, and deleting it drops it. A file an
earlier release wrote, whose `gesture` object is one map, moves
that map under `default` on its next load.

```json
"gesture": {
  "default": { "tap3": null },
  "Coding": { "swipe3:control+option": { "family": "space" } }
}
```

A file a release before this one wrote is moved on its next load:
`trackpad_gesture`'s slots, `modifier_drag`'s `move` and `resize`
— a `"drag"` start becoming a `drag` binding and a `"hover"` start
a `hover_move` one — and `scroll_gesture`'s `pan` and `space_step`,
each as a `swipe2`, a `wheel` and a `wheel_x` binding, become
`gesture` keys, spelled as above.
Where `pan` and `space_step` named one chord, the pan keeps it and
the Space step moves as off. A chord holding `shift` moves only as
its `swipe2` binding: its `wheel` and `wheel_x` bindings are
refused, and do nothing.
A profile's own `pan` or `space_step` moves as its own bindings,
and where it moved off the default it turns off the default's keys,
never the ones `gui.json` moved it to: where `gui.json` also moved
off a default, the base's bindings still fire in that profile
beside the profile's own, and a profile's `""` leaves them on. A
`null` on such a key in the profile's `gesture` object turns it
off.

The other scroll settings are stored in `gui.json` as the
`scroll_gesture` object — `natural_scrolling` (`trackpad`,
`mouse`), `long_swipes`, `step_length` — which a profile's
sparse `scroll_gesture` object overrides field by field, save
`step_length`, which is `gui.json`'s alone; a `step_length`
outside 3–60 is clamped to the range. In the
Settings app the first two are under **Mouse &
Trackpad**, where each row's **Applies to** checklist writes the
base or chosen profiles' overrides; `step_length` is the
**Step length** slider below Long swipes, which spans 3–20 mm. A
stored `step_distance` is removed when the file loads.

The verbs below change the running base only: a profile's own
value still wins, nothing reaches `gui.json`, and the value lasts
until KiwiDesk next loads its config. In a Lua-owned setup —
which a `gesture.bind` or `gesture.unbind` line makes
([What coexists](#what-coexists-with-the-settings-app-and-what-doesnt))
— `init.lua` is where it is kept, and **Adopt into Visual
Editor…** keeps the base it set.

### gesture.bind

**Expects:** an input; keys, spelled as in
[Gesture inputs](#gesture-inputs), `""` for none; then an action:
a family name, `"move"` or `"resize"`, a string of Lua, or a table
mapping directions to Lua and, on a swipe, an axis (`left_right`,
`up_down`) to a family name.

**Does:** binds the input held with those keys, replacing what
they held. It fails on an unknown input or modifier, a repeated
modifier, no action, and every binding the input does not take:
too few keys, `shift` on a wheel, a family the input does not
offer, a grab off `drag` and `hover_move` or anything else on
them, Lua on an input with directions, a table on an input
without them or naming a direction it lacks, and an axis on an
input other than a swipe or holding anything but a family name.
`scroll_gesture.set_pan`, `scroll_gesture.set_space_step`,
`modifier_drag.set_move`, `modifier_drag.set_resize` and
`trackpad_gesture.bind` are retired and fail, naming it. Their
replacement in `init.lua` makes the setup Lua-owned
([What coexists](#what-coexists-with-the-settings-app-and-what-doesnt));
to keep it in the Settings app, bind the gesture under
**Mouse & Trackpad** instead.

**Example:**

```lua
gesture.bind("swipe3", "control+option", "focus")
gesture.bind("drag", "control+command", "move")
gesture.bind("tap5", "", "KiwiDesk.cycle_mode()")
gesture.bind("wheel", "control+option+command", {
  up = "KiwiDesk.focus_space_back()",
  down = "KiwiDesk.focus_space_forward()",
})
```

A fourth argument names the keybinding layer the binding is on,
`default` when it is left out; an empty name fails. A binding on a
layer fires only while that layer is active
([Gestures](#gestures)), and a layer named before
`KiwiDesk.define_layer` defines it keeps its bindings.

```lua
gesture.bind("swipe3", "control+option", "space", "Coding")
```

:::unreleased
A fifth argument says who gets it:
[`profile` or `shared`](#profile-or-shared). Name the layer before it.

```lua
gesture.bind("tap5", "", "KiwiDesk.cycle_mode()", "default", "shared")
```
:::

### gesture.unbind

**Expects:** an input and keys, as for
[`gesture.bind`](#gesturebind).

**Does:** turns that input held with those keys off, a default
included.

**Example:**

```lua
gesture.unbind("tap3", "")
gesture.unbind("drag", "control+option")
```

A third argument names the layer, as for
[`gesture.bind`](#gesturebind).

:::unreleased
A fourth says who gets it:
[`profile` or `shared`](#profile-or-shared).
:::

:::unreleased
### gesture.restore_defaults

**Expects:** `"mouse"` or `"trackpad"`, then optionally `"profile"` or
`"shared"` ([profile or shared](#profile-or-shared)).

**Does:** puts that device's default gestures on the `default` layer
back, live until you save. Gestures you added stay. A profile with
its own gesture on one of those keys keeps its own, set to the
default; one that uses the shared default goes on following it. The
answer's `kept_elsewhere` lists the other profiles that keep a
gesture of their own on one of those keys.

```lua
gesture.restore_defaults("trackpad")
```
:::

### scroll_gesture.set_pan

`scroll_gesture.set_pan` is retired and fails, naming
[`gesture.bind`](#gesturebind). It set the keys held with a scroll
to move focus window by window (default `"control+option"`); a
stored chord is carried into the bindings below. The pan under a
set of keys is the `swipe2` binding's `focus` and the `wheel` and
`wheel_x` bindings' `walk`, turned off with
[`gesture.unbind`](#gestureunbind):

```lua
gesture.bind("swipe2", "option+command", "focus")
gesture.bind("wheel", "option+command", "walk")
gesture.bind("wheel_x", "option+command", "walk")
```

### scroll_gesture.set_space_step

`scroll_gesture.set_space_step` is retired and fails, naming
[`gesture.bind`](#gesturebind). It set the keys held with a scroll
to step between the Spaces of the screen under the pointer (default
`"control+option+command"`); a stored chord is carried into the
bindings below. The Space step under a set of keys is the `space`
family on the `swipe2`, `wheel` and `wheel_x` bindings of those
keys, turned off with [`gesture.unbind`](#gestureunbind):

```lua
gesture.bind("swipe2", "control+command", "space")
gesture.bind("wheel", "control+command", "space")
gesture.bind("wheel_x", "control+command", "space")
```

### scroll_gesture.set_natural_scrolling

**Expects:** a boolean or `"system"`, then optionally
`"trackpad"` or `"mouse"` (default `"system"` for both).

**Does:** on, a scroll gesture steps the way Natural scrolling
moves content; off, the other way. Named, the input
takes the value alone; left out, both do. A swipe on a trackpad
or Magic Mouse reads the trackpad's value and a notched mouse
wheel the mouse's, whatever macOS's Natural scrolling is set
to.

**Example:**

```lua
scroll_gesture.set_natural_scrolling(false, "mouse")
```

`"system"` follows macOS's own Natural scrolling and follows it
again when it changes there; `true` and `false` pin the input
whatever macOS's is set to.

```lua
scroll_gesture.set_natural_scrolling("system")
```

:::unreleased
A last argument, after the input or in its place, says who gets it:
[`profile` or `shared`](#profile-or-shared).

```lua
scroll_gesture.set_natural_scrolling(false, "shared")
```
:::

### scroll_gesture.set_long_swipes

**Expects:** a boolean.

**Does:** on, a swipe moves one window per stretch of travel, on
every layout; off, a swipe moves one window however long it is.
A mouse wheel moves one window per notch either way, as the
section above qualifies. The Space step always steps one Space
per swipe.

:::unreleased
A Scrolling row that follows the fingers takes no steps, so the
setting changes nothing there.
:::

Long swipes are on by default, and each window, the first
included, costs a [step length](#scroll_gestureset_step_length)
of finger travel. Only `focus` and `walk` step more than once in
a touch, whole or on one axis of a table; every other family, and
every three- to five-finger swipe, takes one step per touch.

:::unreleased
A last argument says who gets it: [`profile` or `shared`](#profile-or-shared).
:::

**Example:**

```lua
scroll_gesture.set_long_swipes(true)
```

### scroll_gesture.set_step_distance

`scroll_gesture.set_step_distance` is retired and fails, naming
[`scroll_gesture.set_step_length`](#scroll_gestureset_step_length).
It took points of scroll travel per extra window of a long swipe
(10–1000, default `60`), which macOS's Scrolling speed scaled; a
stored value is dropped and not carried over.

### scroll_gesture.set_step_length

**Expects:** mm, 3–60 (default `8`); a value outside the range
fails.

**Does:** sets the finger travel on the trackpad per window of a
[long swipe](#scroll_gestureset_long_swipes), the first included,
the same at every swipe speed. It applies in every profile,
since no profile overrides it. Settings' **Step length** slider
sets the same value, within 3–20 mm. It is kept, and does nothing,
while long swipes are off.

**Example:**

```lua
scroll_gesture.set_step_length(14)
```

## When Windows No Longer Fit

No layout ever shrinks a window below `min_window_size`. Where
windows stop fitting, the overflow **cascades vertically**:
offset 40 pt downward per window, so every title bar stays
visible and clickable. There is no horizontal (side-reveal)
stacking.

<figure>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 632 664" role="img" aria-label="Windows that no longer fit: a Stack zone hides them behind +n overflow marks and parks them at the screen corner; a Grid scrolls its last row; a Space cascades where not even one window fits at min_window_size, or Stack&#x27;s zones or Track&#x27;s tracks cannot all keep it." font-family="-apple-system, system-ui, sans-serif"><text x="10.0" y="20.0" font-size="13" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">When windows no longer fit</text><text x="10.0" y="40.0" font-size="12" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">Stack: a zone scrolls</text><rect x="10.0" y="48.0" width="260.0" height="170.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><rect x="14.0" y="52.0" width="150.0" height="162.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="89.0" y="137.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">A master</text><rect x="168.0" y="52.0" width="98.0" height="51.3" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="217.0" y="85.0" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="168.0" y="107.3" width="98.0" height="51.3" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="217.0" y="137.3" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><rect x="168.0" y="162.7" width="98.0" height="51.3" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="217.0" y="185.0" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">F</text><rect x="204.0" y="56.0" width="26.0" height="16.0" rx="8" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="1" stroke-width="1.2"/><text x="217.0" y="68.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">+2</text><rect x="204.0" y="194.0" width="26.0" height="16.0" rx="8" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="1" stroke-width="1.2"/><text x="217.0" y="206.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">+3</text><rect x="268.0" y="210.0" width="62.0" height="34.0" rx="3" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2" stroke-dasharray="4 3"/><text x="299.0" y="231.0" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">parked</text><text x="346.0" y="58.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">Zone list: B C D E F G H I. D, E, F show. "+2"</text><text x="346.0" y="73.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">counts B, C; "+3" counts G, H, I. Each waits</text><text x="346.0" y="88.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">parked at the bottom corner, like a Space you</text><text x="346.0" y="103.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">are not on. Focusing one scrolls by the</text><text x="346.0" y="118.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">smallest step that shows it. An overflow mark</text><text x="346.0" y="133.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">takes no room, so nothing resizes.</text><text x="10.0" y="270.0" font-size="12" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">Grid: the last track scrolls</text><rect x="10.0" y="278.0" width="260.0" height="170.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><rect x="14.0" y="282.0" width="81.3" height="79.0" rx="2" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="54.7" y="325.8" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">A</text><rect x="99.3" y="282.0" width="81.3" height="79.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="140.0" y="325.8" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">B</text><rect x="184.7" y="282.0" width="81.3" height="79.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="225.3" y="325.8" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">C</text><rect x="14.0" y="365.0" width="81.3" height="79.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="54.7" y="408.8" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">D</text><rect x="99.3" y="365.0" width="81.3" height="79.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="140.0" y="408.8" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">E</text><rect x="184.7" y="365.0" width="81.3" height="79.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="225.3" y="408.8" font-size="12" text-anchor="middle" fill="currentColor" fill-opacity="1">F</text><rect x="240.0" y="396.5" width="22.0" height="16.0" rx="8" fill="currentColor" fill-opacity="0.32" stroke="currentColor" stroke-opacity="1" stroke-width="1.2"/><text x="251.0" y="408.5" font-size="11" text-anchor="middle" fill="currentColor" fill-opacity="1">+2</text><text x="346.0" y="288.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">Columns first (the default): the last row</text><text x="346.0" y="303.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">scrolls. Rows first: the last column. Here G</text><text x="346.0" y="318.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">and H wait past F.</text><text x="10.0" y="476.0" font-size="12" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">Cascade</text><rect x="10.0" y="484.0" width="260.0" height="170.0" rx="2" fill="currentColor" fill-opacity="0" stroke="currentColor" stroke-opacity="1" stroke-width="2.2"/><rect x="16.0" y="488.0" width="248.0" height="28.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="24.0" y="504.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">A</text><rect x="16.0" y="516.0" width="248.0" height="28.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="24.0" y="532.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">B</text><rect x="16.0" y="544.0" width="248.0" height="106.0" rx="2" fill="currentColor" fill-opacity="0.1" stroke="currentColor" stroke-opacity="0.8" stroke-width="1.2"/><text x="24.0" y="560.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="1" font-weight="600">C</text><text x="346.0" y="494.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">Where not even one window fits at</text><text x="346.0" y="509.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">min_window_size, or Stack&#x27;s zones or Track&#x27;s</text><text x="346.0" y="524.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">tracks cannot all keep it. Each sits 40 pt</text><text x="346.0" y="539.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">lower, so title bars stay clickable. Which</text><text x="346.0" y="554.0" font-size="11" text-anchor="start" fill="currentColor" fill-opacity="0.85">window is in front is not drawn.</text></svg>
</figure>

A Stack zone — master or stack — and each Track track scroll
instead of cascading. A zone shows as many windows as fit at
`min_window_size`. Each shown window gets its minimum plus a
share of what is left, and the rest wait off screen, parked at the screen's bottom corner
like the windows of a Space you are not on. Scrolling moves the
shown windows one slot along the zone; the window scrolling in
appears in its slot at once, and the one scrolling out returns
to the corner. Focusing a
hidden window scrolls the zone by the smallest step that shows
it: the window joins as the last in line (the first, going
back), and the zone hides windows at its other end only until
it fits, so a step reveals one window. A zone at rest keeps the
windows it shows; closing one lets the others grow into the
room.

A window you grew along the zone past what its neighbours could
give keeps that length instead ([resize](#resize)).

Each end of a zone that hides windows shows a "+n" overflow mark
on its edge window, counting that end's hidden windows. Clicking
the mark opens the list of them, nearest first; clicking one
focuses it, which scrolls it in. The arrow keys and Return walk
and pick its rows; Escape or any other key, a click on the list's
header or a click outside closes it. The mark takes no
room, so no window resizes when it appears.

In Stack, `focus` and `swap` along a zone that hides windows
step through them in order, as Track does along a track; a
direction from another zone lands only on a shown window. A
Track [`set_swap_skips_cascade`](#set_swap_skips_cascade) swap
treats hidden windows as ordinary track members.

A zone cascades whole only when not even one window fits in it
at `min_window_size`, and the whole Space cascades when the
master and stack zones, or Track's tracks side by side, cannot
all keep that size.

:::unreleased
A Scrolling column whose windows do not all fit scrolls the same way,
as does a row where the space scrolls up and down.
:::

A Grid scrolls the windows past its cells through its last track
along the fill order: the last row when columns fill first, the
last column when rows fill first. A grid with fixed columns and
rows shows exactly that track's cells, lined up with the tracks
above; an [auto-sized](#gridset_auto_size) grid shows as many
windows there as fit at `min_window_size`. Focus, `swap`, the
overflow marks and their list work as in a Stack zone. A Grid
cascades whole only when not even one cell fits at
`min_window_size`.

In BSP, where a split cannot hold two windows at
`min_window_size`, the windows from the last run of splits in one direction
scroll along that direction as one line: a line of side-by-side
windows scrolls left and right, a stacked one up and down.
Windows split off in the other direction stay where they are.
Focus, `swap`, `resize`
along the line, the overflow marks and their list work as in a
Stack zone. Where the line starts beside a fixed window, under
either [strategy](#bspset_strategy), the mark at that end sits
across the gap between them and covers a few points of that
window. BSP cascades whole only when not even one window fits at
`min_window_size`.

In BSP, the line is `min_window_size` thick across, taken from the
split before it, and that split keeps the ratio you gave it above
that.

An app's own minimum never changes a layout's shape at a swap: in
Stack, Track and Grid no split, ratio, track or count moves for
it, and swapping two windows only exchanges them. In BSP, when a
window opens, closes, hides, minimizes or comes back, leaves full
screen, moves between Spaces, floats or tiles, or goes into the
pocket, a plated
window may take the room it needs across its own cuts, the one
after it first and then the one before it, where every window
beyond them keeps its own minimum, so windows beyond a cut grow or
shrink with it; a split keeps that ratio as it keeps one you set
([resize](#resize))
([#3822](https://github.com/KiwiCanopy/KiwiDesk/issues/3822)). A window whose
app's minimum its cell cannot hold — in a cell or shown in a
line — shows a **cell plate** there instead: a panel in KiwiShelf's
[fill colour](#kiwishelf-colours), drawn opaque, with the app's
icon and the window's title, the icon alone on a narrow cell,
while the window waits at the screen's bottom corner. When the
window takes focus — a focus step, a click on its plate, ⌘Tab — it opens at its own
minimum over its cell, toward the screen edges and other plates
before any shown window, and it closes back into its plate when
focus moves to any other window. KiwiDesk learns an app's minimum
from the sizes the app refuses, so a window arriving can overlap
its neighbour until that refusal is learned. A sticky window
visiting from another Space counts at `min_window_size` there, so
it is never plated as a visitor. Under Reduce Motion a plate
appears and opens at once
([#3808](https://github.com/KiwiCanopy/KiwiDesk/issues/3808)).

A cell plate carries its window's close and minimize buttons at
the top left; they act on the window itself, and a plate too small
for them leaves them out. They are grey glass until the pointer is
over the pair, as on a window in the background, and solid while
Reduce transparency or Increase contrast is on. A minimize button the app lacks or
has turned off shows a refusal on the window
([#3854](https://github.com/KiwiCanopy/KiwiDesk/issues/3854)).

When the plate's close button or `close_window` closes a window
behind a cell plate and its app answers with a sheet — "Save
changes?" — within 10 seconds, the window opens with its sheet in
front, as a click on its plate would. A sheet the app puts up on
its own leaves the focus where it is
([#3876](https://github.com/KiwiCanopy/KiwiDesk/issues/3876)).

For a cascade to read correctly, upper windows must sit *behind*
lower ones. KiwiDesk restores this z-order whenever a window
crosses the master/stack boundary (drag swap, directional `swap`,
`stack.promote` / `stack.demote`). Focusing a window still raises
it to the front, and it stays there until the next boundary
crossing re-stacks the zone.

## Window Rules

:::unreleased
Which windows KiwiHub lists is
[kiwihub.set_window_rule](#kiwihubset_window_rule--kiwihubremove_window_rule)'s.
:::

### float_rules

**Expects:** a Lua table of strings (bundle-id or
bundle-id:title matchers).

**Does:** windows matching any entry float. An app is
named by its **bundle identifier** (e.g. `com.apple.finder`),
not its display name. `"id"` matches every window of the app;
`"id:Title"` matches when the title contains the fragment. The
bundle id is matched case-insensitively; the title fragment is
case-sensitive. See [Finding a bundle
identifier](#finding-a-bundle-identifier). Dialogs, sheets, and
picture-in-picture windows float automatically. Detection is
re-checked as windows come and go and when a title changes, so
an "App:Title" rule catches windows whose titles load late
(Electron/WebKit apps) or change into a match later, and a
window that reported wrong metadata while launching corrects
itself the same way. A manual `make_floating` override is never
reverted by these re-checks.

A rule decides how a window starts:
[`make_tiled`](#make_tiled) tiles a window a rule floats, and it
stays tiled until it closes, through hiding, a Desktop switch and
the re-checks. A window that opens later, the same one reopened
included, floats by the rule again.

Panels and overlays that live above the normal window layer also
float automatically, no rule needed. Windows belonging to apps that
remain accessory processes are tracked but forced floating. If an app
promotes itself to a regular process, its standard windows follow the
normal float-or-tile rules.

A standard window that cannot be resized — its green zoom button is
disabled, as on most Settings and About windows — floats
automatically too, and a window of an app with no Dock icon that
carries its own title-bar buttons on a raised layer (a system
"Join Network" sheet, for one) is floated rather than ignored.

A standard window whose close button is disabled and that offers a
Cancel button instead — Archive Utility's progress window while it
unzips — floats automatically too, and counts as a window that
can't be resized for [`tile_rules`](#tile_rules),
[`set_float_automatically`](#set_float_automatically) and
`explain_window`'s `fixed_size` reason.

This table is the global base. A profile may add rules or remove
inherited ones with its sparse `float_rules` object (`true` adds,
`null` removes). The same profile diff resolves whether the base is
owned by `gui.json` or this hand-written `init.lua`.

**Ghostty's quick terminal** is not managed at all — no space
assignment, no window events.

Transient macOS input-source menus and switcher overlays are
likewise ignored, so pressing the Globe key never creates a
managed window or KiwiDesk focus border. Auxiliary AX proxy
windows with no matching WindowServer window are ignored by the
same policy.

A **shadow window** — a window with no title-bar buttons and no
content beside a real window of the same app (Orion's "Orion
Preview") — is not managed either: it takes no slot and appears
in no bar, whatever its size or position. A `float_rules` entry
does not bring it back. A window with neither buttons nor content
that is the first its app shows is managed after a short wait;
one opened beside a managed window of its app at once.

**KiwiDesk's Settings window** is tracked and **tiled like any
other window** — it takes a layout slot, appears in the App Bar,
and answers `make_floating` / `toggle_floating` and the other
window verbs. Its float rules work the same way yours do, so a
`float_rules` entry can keep it out of the layout permanently.
KiwiDesk's *other* windows are not managed: the setup tour and
the Config Issues window are tracked but always floating, and its
panels — KiwiHub, drag/drop overlays, App Bar
overlays and focus borders — are ignored outright and appear in
no bar and no window list KiwiDesk publishes.

**Example:**

```lua
float_rules = {
    "com.apple.systempreferences",
    "com.apple.finder:Get Info",
}
```

### tile_rules

**Expects:** a Lua table of app bundle identifiers.

**Does:** an app named here tiles the windows KiwiDesk would
otherwise float on a guess: windows that can't be resized, and
every window of an app with no Dock icon. Dialogs, sheets, panels
and raised-layer windows still float, and a `float_rules` entry
for the same app still floats the windows it matches. Matching is
case-insensitive. Like `float_rules`, this table is the global
base, a profile adds or removes entries with its sparse
`tile_rules` object, and the table counts as a setting that makes
`init.lua` the config owner.

**Example:**

```lua
tile_rules = { "com.valvesoftware.steam" }
```

### set_float_automatically

**Expects:** `enabled` (boolean). Default `true`.

**Does:** turns off the guesses `tile_rules` escapes for every
app at once: with `false`, a window floats only through
`float_rules`, a dialog, sheet, panel or raised layer, or your own
`make_floating`.

:::unreleased
A last argument says who gets it: [`profile` or `shared`](#profile-or-shared).
:::

**Example:**

```lua
KiwiDesk.set_float_automatically(false)
```

### ignore_rules

**Expects:** a Lua table of app bundle identifiers.

**Does:** KiwiDesk never manages any window belonging to a matching
app: no state entry, tiling or floating verdict, space
assignment, or window events. Use this for HUDs, menu-bar utilities,
or apps that misbehave when AX-tracked. Use `float_rules` when an app
should remain tracked and visible but never tile.

Matching is case-insensitive and app-wide; title fragments are not
supported. This table is the global base. In `gui.json` it lives at
the root as `ignore_rules`. A profile may add rules or tombstone
inherited ones through its sparse `ignore_rules` object. There is
no Settings control and no session-only `make_unmanaged` command;
GUI profile saves preserve the override unchanged.

**Example:**

```lua
ignore_rules = {
    "com.1password.1password",
    "eu.exelban.Stats",
}
```

After editing `init.lua`, run `kiwidesk reload_config`. Newly ignored
apps leave KiwiDesk state, and apps removed from the list are
discovered again. Ghostty's quick terminal is a built-in exception:
only its panel, not normal Ghostty windows, is ignored.

A newly ignored app's window that KiwiDesk had parked off-screen for
a hidden Space comes back on screen.

A raised Ghostty window with title-bar buttons, such as its
configuration-error window, is one of Ghostty's own windows and is
managed as a float, as is its update alert; the buttonless quick
terminal stays ignored.

**Command bars are ignored automatically.** A Spotlight/Raycast-style
launcher is a menu-bar (accessory) app whose bar is a raised-layer
overlay; KiwiDesk never manages such a window, so the bar is not
tiled, stashed, or pulled along on a space switch. The rule is
generic — accessory app **and** raised window layer — so any
launcher or HUD qualifies without a rule; the app's normal windows
(settings, pickers) stay managed as floats. Raycast's command bar is
additionally recognized by bundle id for setups where Raycast shows
a dock icon and loses the accessory policy.

A raised window of an accessory app, or of Ghostty, counts as one
of its app's normal windows only when it lists title-bar buttons
and macOS does not report it as a system dialog, so Spotlight's
panel on macOS 27 stays ignored.

A raised system dialog without title-bar buttons is ignored even
when its app has a Dock icon, so a menu-bar app's bar stays out of
KiwiDesk while its Settings window is open.

Invisible helper windows are ignored automatically: a raised-layer
window that is fully transparent or sits entirely off-screen (the
lifecycle keepalive some menu-bar apps create) is never tracked.
`ignore_rules` remains the whole-app escape hatch for anything
either heuristic misses.

A window at the screen-saver level or above — a dictation HUD, a
screen-share overlay you draw on — is ignored too, whatever its
app: it covers the screen or hovers over everything, and is never a
window to arrange.

### app_rules

**Expects:** a Lua table mapping app **bundle identifiers** to
space identifiers.

**Does:** new windows of listed apps go to their assigned space.
An app is named by its bundle identifier (case-insensitive), not
its display name. See [Finding a bundle
identifier](#finding-a-bundle-identifier).

Opening a listed app takes you with it: when you launch it,
reopen it with no window showing, or restore its minimized
window yourself — a Dock click, Spotlight, `focus_or_spawn` —
and the window goes to a space other than the one you are on,
KiwiDesk switches to that space and focuses the window. The
windows macOS reopens at login or KiwiDesk finds when it starts,
and the windows a Desktop switch shows you, stay in their space
([#1599](https://github.com/KiwiCanopy/KiwiDesk/issues/1599)).

A new window of a running app takes you there too — ⌘N, File ▸
New, or one the app opens on its own — with the exceptions in
[accepted limitations](accepted-limitations.md)
([#2478](https://github.com/KiwiCanopy/KiwiDesk/issues/2478)).

A popup menu the app opens — a window above the normal window
layer — is not filed by the rule: it opens in the space you are
in. The app's dialogs and panels follow the rule like its other
windows.

A popup with no title-bar button, such as a browser extension's
popup, is not filed by the rule either
([#2475](https://github.com/KiwiCanopy/KiwiDesk/issues/2475)).

When opening the app takes you to its space, a popup it opened
after it came forward, such as a toolbar strip, moves there with
you ([#3189](https://github.com/KiwiCanopy/KiwiDesk/issues/3189)).
Any other popup stays in the space it opened in; see
[accepted limitations](accepted-limitations.md).

**Example:**

```lua
app_rules = {
    ["com.spotify.client"] = "music",
    ["com.apple.mail"]     = "mail",
}
```

The global base lives in `gui.json` when GUI-managed, or in this
`init.lua` otherwise. A stored profile may carry a **sparse per-app
override** (`app_rules` in
the profile JSON): a listed app takes the profile's space while
that profile is active, a `null` entry un-pins an app the base
pins, and unlisted apps inherit the base rule. Edit it from the
Settings app's App Rules section while editing a stored profile.
Profile overrides resolve the same way over a Lua-owned base.

### titled_app_rules

**Expects:** a Lua table mapping `"bundle-id:title"` matchers to
space identifiers.

**Does:** a new window of the app whose title contains the
fragment opens in that space. The bundle id is matched
case-insensitively; the title fragment is case-sensitive, as in
[`float_rules`](#float_rules). A titled rule beats the app's
[`app_rules`](#app_rules) entry; a window no titled rule matches
takes the `app_rules` entry, if any. Among one app's titled
rules the longest fragment wins, and between fragments of equal
length the one first in alphabetical order.

A window whose title arrives after it opens is filed by the first
matching title once, within 30 seconds of opening, while it does
not have the focus and before you click or press a key. A rule never moves a window after that: a later
title change, such as switching tabs, leaves the window where it
is. Windows already open stay where they are when a rule is added
or changed. Opening the app follows its window into the space, as
[`app_rules`](#app_rules) describes.

A Chromium browser with more than one profile, such as Brave or
Chrome, ends each window's title with an en dash and the profile
name (`Inbox - Brave – Work`), so the profile name alone is the
fragment that sends one profile's windows to their own space.

**Example:**

```lua
titled_app_rules = {
    ["com.brave.browser:Work"]     = "work",
    ["com.brave.browser:Shopping"] = "shop",
}
```

A stored profile may carry a sparse `titled_app_rules` override,
read like the `app_rules` one.

### App rule verbs

The `app_rule` table changes the live rules from Lua, the CLI and
an AI app. It is not the [`app_rules`](#app_rules) and
[`float_rules`](#float_rules) globals, which declare the rules in
`init.lua`. A change lasts until a config reload, a profile load, a
Settings Save of the rules or a quit; over the CLI or an AI app,
[`keep_settings`](cli.md#raw-ipc-protocol) keeps it.

#### app_rule.list

**Expects:** nothing.

**Does:** returns the live rules: `app_rules` (bundle id →
Space), `float_rules`, `tile_rules`, `ignore_rules`,
`float_automatically`, the `owner` of the rules (`gui` or `lua`)
and the live `profile`.

It also returns the titled Space rules as `titled_app_rules`
(rule → Space).

#### app_rule.set_space / app_rule.remove_space

**Expects:** a bundle identifier, and for `set_space` a Space that
exists.

Both take an optional title fragment last, which sets or removes
the app's [`titled_app_rules`](#titled_app_rules) entry for it.
Without one they touch only the app's `app_rules` entry.

An app with no bundle identifier is named by its process name, here
and in `app_rule.set_float`, `explain_app` and the `app_rules`,
`float_rules` and `ignore_rules` lists.

**Does:** the app's NEXT windows open in that Space, or stop
doing so; windows already open stay where they are.
`remove_space` refuses an app with no rule.

#### app_rule.set_float / app_rule.remove_float

**Expects:** a bundle identifier, and optionally a title fragment.

**Does:** adds or removes a float rule — the app's every window,
or those whose title contains the fragment. Open windows are
checked again at once. `remove_float` removes exactly the rule
named, so an app's title rules stay unless each is named, and
refuses a rule that is not there.

**Example:**

```lua
app_rule.set_space("com.spotify.client", "music")
app_rule.set_float("com.apple.finder", "Get Info")
```

:::unreleased

#### app_rule.set_tile / app_rule.remove_tile

**Expects:** a bundle identifier. A title fragment is refused.

**Does:** adds or removes the app's [`tile_rules`](#tile_rules)
entry. Open windows are checked again at once. `remove_tile` refuses
an app with no Tile rule.

:::

### Finding a bundle identifier

App rules and the app verbs (`focus_or_spawn`, `spawn_new`,
`gather`) identify an app by its bundle identifier.
The Settings app's pickers list installed apps by name and store
the identifier for you. To find one by hand:

- Ask macOS: `osascript -e 'id of app "Safari"'` →
  `com.apple.Safari`. It answers for any installed app — hidden,
  windowless or not running.
- Or run `kiwidesk get_state` (or the `get_state` command over
  IPC): every window carries a `bundle_id` field alongside its
  display `app` name.
- Or `mdls -name kMDItemCFBundleIdentifier /Applications/Safari.app`.

An app verb passed a running app's name instead is still refused,
and the refusal names that app's identifier:
`app not found: safari — did you mean 'com.apple.Safari'?`.

Identifiers are matched case-insensitively. An app with no bundle
identifier (a rare unbundled helper process) cannot be targeted
by a rule.

## Making Windows Floating or Tiled

`make_floating`, `make_tiled` and `toggle_floating` take an
optional window id from [`get_state`](#get_state), and then act on
that window rather than the focused one:
`KiwiDesk.make_floating(4711)`. An id no managed window carries is
refused, and a window on a Space no screen shows takes its floating
frame when that Space is next shown.

### make_floating

**Expects:** nothing.

**Does:** marks the focused window as floating. It is no longer
tiled: it keeps whatever frame you give it, on the space it
belongs to — it hides with its space and reappears where you
left it when you switch back. (A window that should stay visible
on *every* space is a [sticky window](#sticky-windows), not a
floating one.) A floating window is always kept **above** the
tiled plane: focusing or cmd-tabbing to a tiled window never
buries the float behind it, and two overlapping floats stack
most-recently-focused on top. (To exclude a window from tiling
*without* pinning it above others, use `ignore_rules` — KiwiDesk
then leaves its z-order untouched.) The float survives the
window closing and reopening (matched by app name and title; a
window that closes while untitled has no identity to match and
loses it) and applies only to that window — use `float_rules` to
float every window of an app.

A floating window that is hidden, minimized or on another macOS
Desktop stays floating when it comes back, even if its title
changed meanwhile.

A window that a `float_rules` entry, KiwiDesk's dialog and panel
detection, or its app having no Dock icon already floats is left
as it is, and nothing is remembered for it.

A window a rule floats that `make_tiled` tiled floats again.

**Example:**

```lua
KiwiDesk.make_floating()
```

### make_tiled

**Expects:** nothing.

**Does:** returns the focused window to its space's tiling
layout.

It undoes a `make_floating`: from then on
`float_rules` and KiwiDesk's own detection decide whether it
floats, including rules you add later.

A window a `float_rules` entry floats is tiled, and stays tiled
until it closes; [`make_floating`](#make_floating) floats it again.
It stays tiled across an in-place restart
([Quit & Restart](#quit--restart)), and floats again after any other.
A rule added while the window is tiled this way takes effect when
it next opens. A window floated by KiwiDesk's detection (dialogs,
sheets, panels, raised layers) or because its app has no Dock icon
cannot be tiled: the command does nothing, a pill on the window
names the reason, and over the CLI it fails. A window that floats
only because its Space is in floating layout still floats there.

A window floated only because it can't be resized or its app has
no Dock icon tiles once its app is in [`tile_rules`](#tile_rules)
or [`set_float_automatically`](#set_float_automatically) is off.

Dragging a window out of a floating-layout Space onto a tiled
Space on another screen floats it the way `make_floating` does,
so it stays floating there; `make_tiled` undoes it.

`make_auto` is retired, and `make_tiled` does its job: a call
fails with `make_auto was retired — use make_tiled`.

**Example:**

```lua
KiwiDesk.make_tiled()
```

### toggle_floating

**Expects:** nothing.

**Does:** flips the focused window in one verb — a floating
window is tiled as [`make_tiled`](#make_tiled) tiles it, and a
tiled one floated as [`make_floating`](#make_floating) floats it.
On a floating-layout Space every window floats, so the window
does not move there (its Space Bar glyph still shows the float
badge or loses it); the flip decides whether it keeps floating
once a command moves it to a tiled Space or the Space changes
layout. It is bound to `control+option+f` by default
and is the only float verb offered in the Settings shortcut
list; the explicit `make_*` verbs remain for scripts that need a
specific direction.

The window's on-window floating mark follows the setting as its
Space Bar float badge does.

**Example:**

```lua
KiwiDesk.bind("cmd+alt+f", function()
    KiwiDesk.toggle_floating()
end)
```

### center_floating

**Expects:** nothing.

**Does:** moves the focused floating window to the middle of its
screen, clear of the bars, at the size it has. Its screen is the one
showing the Space the window is drawn on, so a sticky window and a
pocket window that is out stay where you are looking. A window larger
than that area keeps its size and sits against the area's top or left
edge, so its title bar is in reach
([accepted limitations](accepted-limitations.md)).

It works under either [`set_float_placement`](#set_float_placement)
and follows
[`animations.set_on_state_change`](#animationsset_on_state_change). A
window already centred stays put and the call succeeds.

A full-screen window is refused with `the focused window is
fullscreen`, and a tiled one with `the focused window is not
floating`, which never floats it. Each shows a pill on the window.

A maximized floating window goes back to the frame it had first, and
that frame is centred.

No shortcut comes with it. Bind it in init.lua or in Settings' Lua
bindings drawer.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+shift+c", function()
    KiwiDesk.center_floating()
end)
```

### size_floating

**Expects:** a width and a height in points, both positive; or
nothing.

**Does:** sizes the focused floating window, keeping its centre where
it is, and keeps it on its screen clear of the bars. With nothing it takes [`set_float_size`](#set_float_size)'s
size, else the size [`set_float_placement`](#set_float_placement)
measures from the screen. A size that does not fit the screen, or
that passes a limit KiwiDesk has learned for the app, lands as close
as it can and shows a pill.

It follows
[`animations.set_on_state_change`](#animationsset_on_state_change),
refuses a full-screen or a tiled window the way
[`center_floating`](#center_floating) does, and does nothing while
you drag the window. A maximized floating window goes back to the
frame it had first, and that frame is sized.

No shortcut comes with it. Sizes you return to often are bindings
calling it with different numbers:

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+shift+1", function()
    KiwiDesk.size_floating(800, 600)
end)
KiwiDesk.bind("ctrl+alt+shift+2", function()
    KiwiDesk.size_floating(1100, 800)
end)
KiwiDesk.bind("ctrl+alt+shift+3", function()
    KiwiDesk.size_floating(1400, 1000)
end)
```

### move_floating

**Expects:**

- An axis: `"x"` or `"y"`.
- A delta in points. A positive `"x"` moves right and a positive `"y"`
  moves down.

**Does:** moves the focused floating window by the delta, at once,
with no animation. It stops at the edge of the area its screen leaves
clear of the bars and never crosses onto another screen. Stopping
there shows a pill. A window you dragged past that edge stays where it
is if you move it further out, and comes back freely. A window larger
than the area reaches its top or left edge and goes no further.

The edge is the screen's visible edge, as a drag reaches it: a bar on
the top edge stops the window going up, and a bar on the bottom or a
side does not stop it (#3163).

Two calls closer together than the app reports the first move can
land as one, as a fast run of `resize` presses can
([accepted limitations](accepted-limitations.md)).

Hold the key and the window glides, as a held
[`resize`](#resize) does, until you let go or it reaches the edge,
where it stops without a pill.

It reaches a sticky window and a pocket window that is out, on the
Space they are drawn on, and leaves them filed where they are. A
maximized window beneath a floating one stays maximized. A full-screen
window is refused with `the focused window is fullscreen`, and a tiled
one with `the focused window is not floating`, each with a pill.

A maximized floating window goes back to the frame it had first, and
moves from there.

No shortcut comes with it. Bind it in init.lua or in Settings' Lua
bindings drawer.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+shift+l", function()
    KiwiDesk.move_floating("x", 20)
end)
```

## Opening and Closing Windows

[`new_window`](#new_window) and [`close_window`](#close_window) take an
optional window id from
[`get_state`](#get_state) and act on the focused window
otherwise. They reach another app through Accessibility and
return before it answers, so a refusal only the app can give
shows as a pill on screen and a line in the log, never as an
error here. KiwiDesk's own windows are refused.

### new_window

**Expects:** optionally a window id.

**Does:** brings that window's app forward and presses its
**File ▸ New Window** — the File-menu item with the shortcut ⌘N
(or ⇧⌘N) whose title names a window. An app with no such item
opens nothing, and a pill says so. A new window its App Rule
files into another Space takes you there, as opening the app
would ([accepted limitations](accepted-limitations.md)).

**Example:**

```lua
KiwiDesk.bind("cmd+alt+n", function()
    KiwiDesk.new_window()
end)
```

### close_window

**Expects:** optionally a window id.

**Does:** presses that window's close button, so the app
answers unsaved work its own way. A window with no close button
stays open, and a pill says so.

:::unreleased
A named window may also be minimized, or on a macOS Desktop no screen
shows; KiwiDesk does not go there.
:::

**Example:**

```lua
KiwiDesk.bind("cmd+alt+w", function()
    KiwiDesk.close_window()
end)
```

:::unreleased
### minimize_window

**Expects:** optionally a window id.

**Does:** minimizes that window, or the focused one. A window that is
minimized already stays so. A full-screen window, and one on a macOS
Desktop no screen shows, are refused. A window with no minimize button
stays, and a pill says so.

**Example:**

```lua
KiwiDesk.bind("cmd+alt+m", function()
    KiwiDesk.minimize_window()
end)
```

### unminimize_window

**Expects:** a window id, which [`explain_app`](#explain_app) lists
under `minimized`.

**Does:** brings a minimized window back without going to it. A window
that is not minimized stays as it is. One whose app is hidden, or that
was minimized on a macOS Desktop no screen shows, is refused.

**Example:**

```lua
KiwiDesk.unminimize_window(4711)
```

### quit_app

**Expects:** an app's bundle id.

**Does:** asks the app to quit, as its own **Quit** does, so it asks
about unsaved work its own way. KiwiDesk never forces a quit. An app
that is not open, Finder and KiwiDesk are refused; the CLI's
[`quit_kiwidesk`](cli.md#commands) quits KiwiDesk.

**Example:**

```lua
KiwiDesk.bind("cmd+alt+q", function()
    KiwiDesk.quit_app("com.apple.Music")
end)
```

### hide_app / unhide_app

**Expects:** an app's bundle id.

**Does:** hides the app and all its windows, or shows a hidden app again
without going to it. An app that is not open, and KiwiDesk itself, are
refused.

**Example:**

```lua
KiwiDesk.bind("cmd+alt+h", function()
    KiwiDesk.hide_app("com.apple.Music")
end)
```
:::

## Sticky Windows

A **sticky** window stays present on every space instead of
hiding with its home space — KiwiDesk's own analog of Mission
Control's "Assign To → All Desktops". The user guide's [Sticky
Windows](user-guide.md#sticky-windows) section covers the
everyday behavior; what follows is the Lua-facing model.

Stickiness is a per-window flag on a live window; there is no
app-matcher rule list. The flag survives the window closing and
reopening, matched by app name and title like the float
override. It is orthogonal to floating: a floating sticky
window keeps its own frame everywhere, and a tiled sticky
window tiles into every space's layout at a slot derived from
its rank among its home space's tiles, clamped to the target
space's count — nothing is stored. The window is a member of
exactly one space, its home; reordering it there moves its
derived slot on every space, while a swap or bar drag targeting
it on a foreign space does nothing. On a crowded space a tiled
sticky window keeps a fully visible slot and a non-sticky window
overflows in its place.

A sticky window that is hidden, minimized or on another macOS
Desktop keeps its flag and its
[`override_sticky_reach`](#override_sticky_reach) pin when it comes
back, even if its title changed meanwhile.

Sticky comes in two scopes:

- **Sticky** (`make_sticky` / `toggle_sticky`) — present on
  every space of **every** screen. Wears the `pin.fill` mark.
- **Screen sticky** (`make_display_sticky` /
  `toggle_display_sticky`) — present on every space of **one**
  screen: the screen its home space lives on. Wears the pin
  with a small screen at its corner.

Both share one off-switch (`make_unsticky`), and each verb sets
its own scope outright — `make_sticky` on a screen-sticky window
turns it global, and vice versa. On a single screen the two
scopes coincide.

`move_to_space` is guarded: a **global** sticky refuses any
target; a **screen** sticky refuses a target on the *same*
screen and accepts one on *another* screen, which re-homes it
to that screen. A refused move shows a brief pill on the
window.

A sticky window is marked in its top-right corner
(`sticky.set_mark`), and the same per-scope badge rides its Space Bar
glyph, listed under whichever space is current
(`space_bar.set_sticky_badge`).

Prefer sticky over an `ignore_rules` entry for "keep this
visible everywhere": an ignored window loses tracking, focus
navigation, borders, and its bar tile; a sticky window stays
fully managed.

:::unreleased
A sticky window stays on its **macOS Desktop**. Where macOS lets
KiwiDesk use the window-management bridge (not on
[27.3](accepted-limitations.md)),
[`sticky.set_desktop_reach`](#stickyset_desktop_reach) brings every
sticky window along when you switch Desktop, and
[`override_sticky_reach`](#override_sticky_reach) one window.
Mission Control shows a carried window on one Desktop at a
time: the one you are on.
:::

### make_sticky

**Expects:** nothing.

**Does:** marks the focused window **globally** sticky — visible
on every space of every screen. No mode argument: the window
keeps its existing floating or tiled state. Overrides screen
sticky if the window already had it.

**Example:**

```lua
KiwiDesk.make_sticky()
```

### make_display_sticky

**Expects:** nothing.

**Does:** marks the focused window sticky to its **home
screen** — the screen its home space lives on, even while it
shows on another — visible on every space of that one screen,
not on other screens. Moving it to a space on another screen re-homes
it there. Overrides global sticky if the window already had it.

On a screen [split into areas](#set_display_areas) the window
draws in the area its home space lays out in.

**Example:**

```lua
KiwiDesk.make_display_sticky()
```

### make_unsticky

**Expects:** nothing.

**Does:** clears the focused window's sticky flag — it hides
with its home space again like any other window.

**Example:**

```lua
KiwiDesk.make_unsticky()
```

### toggle_sticky

**Expects:** nothing.

**Does:** flips the focused window between **global** sticky and
off. Offered as a bindable row in the Settings shortcut list;
the `make_*` verbs set a specific direction. Toggling global on
a screen-sticky window switches it to global.

**Example:**

```lua
KiwiDesk.bind("cmd+alt+s", function()
    KiwiDesk.toggle_sticky()
end)
```

### toggle_display_sticky

**Expects:** nothing.

**Does:** flips the focused window between **screen** sticky
(its home screen only) and off. Toggling screen sticky on a
global-sticky window switches it to screen sticky.

It has no default shortcut and no row in Settings ▸ Shortcuts;
bind it in `init.lua` or the Shortcuts ▸ Personal ▸ Lua bindings
drawer, where
a shortcut you gave it is listed. A stored `⌃⌥P` running it —
`✦P` with **Shortcuts use** set to `✦`, and either one in a
profile's own shortcuts — is moved to [`pocket`](#pocket) once,
the first time this version reads the file: `gui.json`, each
profile and a backup's copies. A shortcut you give it after that
stays.

**Example:**

```lua
KiwiDesk.bind("cmd+alt+d", function()
    KiwiDesk.toggle_display_sticky()
end)
```

### toggle_maximized

**Expects:** nothing.

Or an axis, `"height"` or `"width"`, then optionally a share from
0.1 to 1 and an anchor, `"center"` or `"in_place"`.

**Does:** makes the focused tiled window fill its screen —
the whole area between the menu bar and the Dock, with no gaps —
and hides both bars on that screen, without a macOS full-screen
Desktop. The rest of the Space keeps its layout behind it. A
second call puts the window back in its slot; so does moving
focus to another tiled window of the Space, and the window
leaving the layout (closed, minimized, floated or moved). A
swap, resize, layout change or reset of sizes
puts it back first, then acts, and a mouse drag of it puts it
back; a command that refuses leaves it as it is. Focus on a
floating window, a switch to another Space or Desktop and back,
or KiwiDesk's own restart leaves it filling the screen. Bound to
`⌃⌥M` by default.

The bars are not stood down: both bars read as `"hidden"` on that
screen, so a bar's shortcut shows it over the window.

Under [`kiwishelf.set_menu_bar_icon`](#kiwishelfset_menu_bar_icon)'s
default, `"auto"`, the menu-bar item names the Space.

The pocket rests there as its handle while
[`kiwishelf.set_maximized_visibility`](#kiwishelfset_maximized_visibility)
is `"auto"` and the pocket is not `"hidden"`.

By default, moving the pointer to a bar's screen edge brings it in
too
([`kiwishelf.set_maximized_visibility`](#kiwishelfset_maximized_visibility)).
A Height or Width maximize does the same only where the window
reaches into a bar's strip.

A floating window fills its screen the same way, on any layout,
and a second call puts it back at the frame it had. Moving focus
to a tiled window of the Space puts it back too, as does tiling it
or putting it in the Pocket; focus on another floating window keeps
it, and the maximized window stays beneath that one. On a Floating
layout Space nothing is tiled, so only a second call or the window
leaving ends it. `move_floating`, `center_floating`, `size_floating`,
a resize and a mouse drag put it back first; a mouse resize of its edge keeps the
new size instead. Fails with a pill on a dialog, a panel or a
full-screen window. A floating window takes an axis too,
and `"in_place"` centres it on the frame it had.

A pocket window out of the Pocket maximizes as any floating window
does, and marking a maximized floating window with
[`toggle_pocket_window`](#toggle_pocket_window) keeps it maximized.
Put back in the Pocket while maximized, it comes out maximized again,
in the shape it had, on the Space it comes out on, and a second press
returns it to the frame it comes out at. Where that Space already
holds a maximized window, or would refuse a Maximize, it comes out at
that frame instead, with no pill.

A sticky window fills the screen of the Space it is drawn on. Its
maximize ends when you leave that Space, and it does not come back
when you return. KiwiDesk's own restart ends it too while the
window is away from its home Space. One
maximized on its home Space leaves with its Desktop and comes back
maximized, as any window does, unless
[`sticky.set_desktop_reach`](#stickyset_desktop_reach) carries it
along.

With [`maximize.set_follow_focus`](#maximizeset_follow_focus) on
when it is made, moving focus to another tiled window moves the
maximize there instead of ending it.


With an axis, the window fills that axis of the same area and
takes a share of the other: `"height"` runs top to bottom at a
share of the width, `"width"` side to side at a share of the
height. The share and the anchor default to the row
[`maximize.set_share`](#maximizeset_share) and
[`maximize.set_anchor`](#maximizeset_anchor) store for the shape
of the window's screen. It centres on the
screen, or with `"in_place"` on the window's own slot, moved back
inside the screen where it would cross an edge. The bars hide
only where the window reaches into their strip, and the focus
ring stays. A call with the same shape puts the window back; a
call with another shape changes it in place. Bound to `⌃⌥⇧M`
(height) and `⌃⌥⌘M` (width) by default.

A Space's own value, set with
[`maximize.set_share_override`](#maximizeset_share_override) or
[`maximize.set_anchor_override`](#maximizeset_anchor_override),
outranks its screen shape's row. On a Monocle Space a tiled window
refuses an axis with "On Monocle, a tiled window already fills the
screen"; a floating
window there may still take one, and a full Maximize is unchanged.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+m", function()
    KiwiDesk.toggle_maximized()
end)
```

```lua
-- A centred editor column, two thirds of the screen wide.
KiwiDesk.bind("ctrl+alt+e", function()
    KiwiDesk.toggle_maximized("height", 2 / 3)
end)
```

A share is a number from 0.1 to 1, a fraction of the screen, or a
string ending in `pt`, a length that is the same on every screen,
`"1100pt"`, from 100 pt. A length longer than the screen's axis
fills that axis. A number above 1 is refused, never read as points.
A point is a macOS point, a logical pixel: two backing pixels on a
Retina screen, never the typographic 1/72 inch. Like CSS's `px`,
it is no physical length.

```lua
-- A 1100 pt reading column on any screen.
KiwiDesk.bind("ctrl+alt+r", function()
    KiwiDesk.toggle_maximized("height", "1100pt")
end)
```

### maximize.set_share

**Expects:** an axis, `"height"` or `"width"`, a share from 0.1 to
1, and optionally a screen shape: `"laptop"`, `"widescreen"`,
`"ultrawide"`, `"super_ultrawide"` or `"portrait"`.

**Does:** sets the share of the other axis that
[`toggle_maximized`](#toggle_maximized) takes for that axis on a
screen of that shape: for `"height"` the window's width as a share
of the screen's, for `"width"` its height. Without a shape it sets
every shape. A window already maximized keeps the shape it was
given.

| Shape | Screen | `"height"` | `"width"` |
|---|---|---|---|
| `"laptop"` | under 1900 pt wide | 0.75 | 0.667 |
| `"widescreen"` | every other screen | `"1280pt"` | 0.5 |
| `"ultrawide"` | 3000 pt wide or more, or 2.1:1 | `"1280pt"` | 0.5 |
| `"super_ultrawide"` | 3:1 or wider | `"1280pt"` | 0.5 |
| `"portrait"` | taller than wide | 0.75 | 0.5 |

The defaults are the two right-hand columns.

The share may also be a length, `"1280pt"`, as
[`toggle_maximized`](#toggle_maximized) takes;
[`get_settings`](#get_settings) returns one as `{points = 1280}`,
which every share setter also takes. The `"1280pt"` cells are new:
an earlier release stored 0.5, 0.333 and 0.25 there, and a profile
it saved keeps them.

**Example:**

```lua
maximize.set_share("height", 0.6, "widescreen")
```

### maximize.set_anchor

**Expects:** `"center"` or `"in_place"`, and optionally a screen
shape, as [`maximize.set_share`](#maximizeset_share) takes.

**Does:** sets where a Maximize Height or Width grows from on a
screen of that shape: `"center"` centres it on the screen,
`"in_place"` on the window's own slot, moved back inside the
screen where it would cross an edge. A wider share in place covers
part of a neighbour. Without a shape it sets every shape. Default
`"in_place"` on `"ultrawide"` and `"super_ultrawide"`, `"center"`
elsewhere. A full Maximize ignores it.

**Example:**

```lua
maximize.set_anchor("center", "ultrawide")
```

### maximize.set_share_override

**Expects:** a Space id, an axis, `"height"` or `"width"`, and a
share from 0.1 to 1, or `nil` to clear that axis.

**Does:** sets that Space's own share for the axis, over the row
[`maximize.set_share`](#maximizeset_share) stores for its screen
shape. The other axis keeps its screen's row. A binding's own share
still wins. A window already maximized keeps the shape it was
pressed with. Settings ▸ Spaces sets it in the Space's
**Customize** editor, as **Maximize Height** and **Maximize
Width**; [`get_settings`](#get_settings) with the Space folds it in.

**Example:**

```lua
maximize.set_share_override("editor", "height", 2 / 3)
```

The share may also be a length, `"1100pt"`, as
[`toggle_maximized`](#toggle_maximized) takes.

### maximize.set_anchor_override

**Expects:** a Space id and `"center"` or `"in_place"`, or `nil` to
clear it.

**Does:** sets where a Maximize Height or Width grows from in that
Space, over the row [`maximize.set_anchor`](#maximizeset_anchor)
stores for its screen shape. A window already maximized keeps the
shape it was pressed with. The **Customize** editor's row is
**Maximize from**.

**Example:**

```lua
maximize.set_anchor_override("editor", "center")
```

### maximize.set_follow_focus

**Expects:** `true` or `false` (default `false`). Settings ▸ Layout
Defaults ▸ Maximize ▸ Maximize follows focus.

**Does:** with `true`, a Maximize made after the call moves to the
tiled window focus lands on instead of ending, in every shape. Only
the focused window fills; every other window keeps its place, so a
focus key moves by the layout's own slots: in a 2×2 grid with
bottom-left maximized, focus up fills top-left. Each step resizes two
windows, the one arriving and the one left, save a full Maximize on a
Monocle Space, where every window already fills the screen and a
step only raises one. A Maximize already on
screen keeps the switch it was made with. A float taking focus, a
swap, a resize or a layout change behave as for any Maximize.

**Example:**

```lua
maximize.set_follow_focus(true)
```

### toggle_tiling

**Expects:** nothing, or a Space id.

**Does:** turns tiling off for the active Space, or the Space
named, and back on with the next call. With tiling off, KiwiDesk
stops arranging that Space's windows and leaves them where they
are, as a Floating Space does, without gathering them; a drag
moves a window without reordering the Space. Turning tiling back
on puts each window back in its place, adds windows opened in
the meantime at the end and drops the ones closed. Bars, rings
and every shortcut keep working, unless
[`tiling.set_off_hides_borders`](#tilingset_off_hides_borders) or
[`tiling.set_off_hides_bars`](#tilingset_off_hides_bars) hides
them. The Space Bar marks the Space with a pause symbol, and the
quick menu's "Tiling Off for This Space" row shows the state. It
lasts until KiwiDesk quits; a restart in place keeps it. Bound to
`⌃⌥T` by default.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+t", function()
    KiwiDesk.toggle_tiling()
end)
```

### set_tiling

**Expects:** a boolean, then optionally a Space id.

**Does:** turns tiling on (`true`) or off (`false`) for the
active Space, or the Space named, as
[`toggle_tiling`](#toggle_tiling) does, without reading the state
first.

**Example:**

```lua
-- Space 3 holds a screen share: leave its windows alone.
KiwiDesk.set_tiling(false, 3)
```

### set_tiling_start_global

**Expects:** a boolean.

**Does:** sets whether a Space starts with tiling on where neither
the profile ([`tiling.set_start`](#tilingset_start)) nor the Space
says. Default `true`. A Space whose tiling a toggle set keeps that
choice; every other Space follows the new value at once.
App-wide, for this session only; it never reaches a file. The
stored value is the "Spaces start with tiling on" row's All
profiles value, under Shortcuts ▸ Built-in ▸ Size & float.

**Example:**

```lua
KiwiDesk.set_tiling_start_global(false)
```

### tiling.set_start

**Expects:** a boolean or `nil`, then optionally a Space id.

**Does:** sets whether this profile's Spaces start with tiling
on, or with a Space id whether that Space does. A Space's value
wins over the profile's, and the profile's over
[`set_tiling_start_global`](#set_tiling_start_global); `nil`
removes the value, so the level above decides. The profile's
value is the "Spaces start with tiling on" row's own entry for that
profile; the Space form has no row. A Space whose
tiling a toggle set keeps that choice; every other Space follows a
new value at once.

**Example:**

```lua
tiling.set_start(false, "Share")
```

### tiling.set_off_hides_borders

**Expects:** a boolean.

**Does:** sets whether a Space with tiling off hides its focus
border, as Settings' "Hide the focus border while tiling is off"
row does under Shortcuts ▸ Built-in ▸ Size & float. Default `false`.
For this session only. Sticky and floating marks stay.

:::unreleased
A last argument says who gets it: [`profile` or `shared`](#profile-or-shared).
:::

**Example:**

```lua
tiling.set_off_hides_borders(true)
```

### tiling.set_off_hides_bars

**Expects:** a boolean.

**Does:** sets whether a Space with tiling off hides the bars on
its screen, as Settings' "Hide the bars while tiling is off" row
does under Shortcuts ▸ Built-in ▸ Size & float. Default `false`.
For this session only. Every bar and the Pocket then act as if set
to Hidden on that Space: gone at rest, and a bar's shortcut still
shows it.

:::unreleased
A last argument says who gets it: [`profile` or `shared`](#profile-or-shared).
:::

Wherever [`kiwishelf.set_menu_bar_icon`](#kiwishelfset_menu_bar_icon)
lists the Space — on that Space under `"auto"`, and always under
`"identifier"` and `"layout"` — the menu-bar item adds the pause
symbol after it.

**Example:**

```lua
tiling.set_off_hides_bars(true)
```

### pocket

**Expects:** nothing, or a window id.

**Does:** keeps pocket windows one key away. Mark one
with [`toggle_pocket_window`](#toggle_pocket_window); each
`pocket` call takes the next step:

- **Nothing marked:** marks the focused window and pockets it, a
  focused-window command like `make_floating`. It is parked
  off-screen — not minimized — belongs to no Space and is drawn on
  no bar, and focus moves on within the Space. A tiled window takes
  the frame [`set_float_placement`](#set_float_placement)'s
  `"center"` gives a window turned floating; under `"keep"`, or
  already floating, it keeps its size. Fails
  on a window in native full screen and on a transient panel or
  popup.
- **Pocketed:** takes it out onto the active Space's screen,
  floating and focused, at the frame it last had on that screen,
  else centred at its own size. A take-out never resizes it.
- **Out:** puts it back in the pocket, focused or not. If it had
  the focus, the focus goes back to the window it came out over
  where that is still on the Space, else to the Space's focused
  window.

A window put back while maximized comes out maximized again, as
[`toggle_maximized`](#toggle_maximized) says, so that take-out does
resize it.

While the window's app is hidden, taking it out or putting it back
fails with `the pocket window's app is hidden or relaunching` until
the app is shown again.

An app that quit while hidden empties the pocket at the next call. A
`move_to_space` or `swap` naming the pocketed window's id is
refused.

`pocket` also takes a window id, as the bar menus' Pocket Window
does: that window goes in, marked first, as
[`toggle_pocket_window`](#toggle_pocket_window) would mark it.

The pocket holds every marked window, in the order each last went in,
and a call puts away before it takes out: while a marked window is
out, it puts back the focused one, else the one focused last. Only
with every marked window in does it take one out, the one put in last.

Out of the pocket the window floats on every Space, as a
[global sticky](#make_sticky) window does, and a move to another
Space is refused with the same pill. Move and resize it
like any float: the frame it has when you put it back is kept for
the screen that frame sits on, and it comes out at that frame on
that screen.

:::unreleased
A pocket window stays on its macOS Desktop, in the pocket or out.
`pocket` steps past the ones on a Desktop you are not on, and with
none on this Desktop it marks and pockets the focused window.
`pocket` or [`focus_window`](#focus_window) naming one in the pocket
of another Desktop does not bring it over, and
[`sticky.set_desktop_reach`](#stickyset_desktop_reach) never brings a
pocket window along. Out of the pocket,
[`move_to_desktop`](#move_to_desktop) moves it as it moves any window
sticky everywhere; in the pocket it is refused.
:::

Out of the pocket it wears the pocket mark inside its top-right
corner, whatever [`sticky.set_mark`](#stickyset_mark) and
[`floating.set_mark`](#floatingset_mark) say, and no mark while it
is presenting; [`pocket.set_color`](#pocketset_color)
colors it. Its Space Bar glyph wears the pocket
badge at the glyph's bottom-right corner, beside the floating badge,
and no sticky badge;
[`space_bar.set_sticky_badge(false)`](#space_barset_sticky_badge)
hides it with the others.

macOS focusing a pocketed window — `⌘-Tab` to its app, a Dock
click, a notification — takes it out as a call would, and so do
[`focus_window`](#focus_window) with its id and picking it with
Return or **⇧Return** under **Pocket** in KiwiHub's
[window switcher](#kiwihubshow).

Closing the window, minimizing it, quitting its app or unmarking it
empties the pocket; hiding the app keeps it. While the window is in the pocket
or out of it, `make_tiled`, `toggle_floating`, every
`make_*sticky` and `toggle_*sticky` verb and
`override_sticky_reach` are refused, with a pill: "Pocket windows
always float" or "Pocket windows are always sticky";
`make_floating` succeeds and changes nothing.
A lens's focus keys never skip a window that is out.
[`get_state`](#get_state) names the window's state in its `pocket`
field.

While a pocket window is out, KiwiVision keeps it clear, focused or
not. While it has the focus, the window you focused last outside the
pocket stays clear too; under a lens, the lens decides that one. Once
that window is closed, hidden or on a Space not shown, only the
pocket window is clear.

Quitting KiwiDesk files a pocketed window into the active Space as
a float, laid out with the others, and leaves a window that is out
where it is, as a float. An update's relaunch and
`kiwidesk service restart` keep it in the pocket. Bound to `⌃⌥P`
by default
([#2446](https://github.com/KiwiCanopy/KiwiDesk/issues/2446)).

:::unreleased
A window in the pocket of a Desktop no screen shows
[stays parked](accepted-limitations.md) when KiwiDesk quits.
:::

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+p", function()
    KiwiDesk.pocket()
end)
```

### toggle_pocket_window

**Expects:** nothing.

**Does:** marks the focused window as the [pocket](#pocket) window,
or unmarks it, a focused-window command like `make_floating`.
Marking floats it at once at the frame
[`set_float_placement`](#set_float_placement) gives a window turned
floating (a window already floating keeps its frame), and leaves it
out of the pocket: on every Space, wearing the pocket
mark. Unmarking tiles it on the active Space, as
[`make_tiled`](#make_tiled) does; a window detection floats stays
floating.
A window a float rule floats is tiled too, as `make_tiled` tiles
it.

:::unreleased
Unmarked in the Space it was put in the pocket from, with the same
profile and on the same Desktop, it goes back to its old place in the
layout, with its own size and Track column. Anywhere else it joins the
end of the Space, as does a window that a float rule or detection floated.
:::

A
pocketed window is never the focused one, so take it out
with [`pocket`](#pocket) before unmarking it. Fails on a window in
native full screen and on a transient panel or popup. Bound to
`⌃⌥⇧P` by default
([#2675](https://github.com/KiwiCanopy/KiwiDesk/issues/2675)).

A call on another window marks it too, beside the others.

`toggle_pocket_window` also takes a window id, as the bar menus'
Remove from Pocket does: it marks or unmarks that window instead of
the focused one, and unmarks a pocketed window without taking it
out first.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+shift+p", function()
    KiwiDesk.toggle_pocket_window()
end)
```

### pocket_app

**Expects:** an app's bundle id.

**Does:** an app's own Pocket key. The first call opens a new
window of the app, launching it if it is not running, and that
window arrives out of the [pocket](#pocket): floating, on every
Space, focused. A running app gets its File ▸ New Window, also
when its windows are all on another Desktop; one with no window on
this Desktop, minimized ones included, and no New Window is
reopened, and one showing a window without a New Window fails with
a pill. Each later call puts it away or takes it out,
as `pocket` does for the other pocket windows. Its app rule's
"Open in a Space" does not apply to it.

:::unreleased
Each macOS Desktop keeps its own: called on a Desktop without one,
`pocket_app` opens a new window there and leaves the app's other
pocket windows on theirs.
:::

The window is tied to the app while a shortcut's whole body is
the one call `KiwiDesk.pocket_app("<bundle id>")`, its argument in
double quotes, and no Pocket verb but that shortcut moves it:
`pocket` steps past it, and `pocket` naming it or
[`toggle_pocket_window`](#toggle_pocket_window) on it fails with
a pill naming its key. Remove the shortcut
and the window becomes an ordinary window again, on the Space you
are on; a profile that leaves the shortcut out keeps the tie, and
the key works again when you switch back. Closing the window or
quitting the app frees the key, and the next call opens a fresh
window. If the app is hidden, the call shows it again. Settings ▸
Shortcuts ▸ Built-in ▸ Pocket writes this shortcut: one row per
app, added with **Give an app its own Pocket key…**.

Called with no such shortcut — from the CLI, say — the window it
opens is an ordinary pocket window. Fails
with `app not found: <id>` for an app macOS cannot find.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+t", function()
    KiwiDesk.pocket_app("com.mitchellh.ghostty")
end)
```

### override_sticky_reach

**Expects:** one of `on`, `off`, `auto`.

**Does:** pins the focused window's Desktop reach against the
global `sticky.set_desktop_reach` toggle — `on` keeps this
window following you across macOS Desktops even with the toggle
off, `off` leaves it on the Desktop it lives on even with the
toggle on, and `auto` clears the pin so the toggle rules again.
Session state: the pin does not survive the window closing.
Without the window-management bridge the pin is recorded but
nothing is carried.

**Example:**

```lua
-- The player follows me everywhere, whatever the toggle says.
KiwiDesk.override_sticky_reach("on")
```

### sticky.set_mark

**Expects:** boolean (default `true`).

**Does:** shows or hides the on-window sticky mark — the small
glyph at a sticky window's top-right corner, and the carrier
for sticky's refusal pills (home-space, move-blocked), which
go silent with it. Off while the Space Bar is not shown leaves sticky state with no mark at all; neither
this setting nor the Settings app's toggle refuses that.

**Example:**

```lua
sticky.set_mark(false)
```

### sticky.set_color

**Expects:** a hex color string `#RRGGBB` or `#RRGGBBAA`, or an
empty string `""` for **Automatic** (default `""`).

**Does:** tints the sticky mark — the on-window mark and the
Space Bar sticky badge read this one value.
`""` is Automatic: the badge keeps the count-badge fill and the
mark is a neutral glyph on glass that flips black/white with
light and dark mode. Any non-empty value must parse as a hex
color.

**Example:**

```lua
sticky.set_color("#3D6FE8")  -- a blue sticky mark
sticky.set_color("")          -- back to Automatic
```

The color paints the sticky glyph itself, on the mark and on the
Space Bar badge: the mark stays clear glass, or a neutral plate
with Liquid Glass off, and the badge keeps the count-badge disc.
`""` keeps the label ink.

### sticky.set_desktop_reach

:::unreleased
**Expects:** boolean (default `false`).

**Does:** on, carries every sticky window of either scope along when
its screen switches **macOS Desktop**, so it is already there when you
arrive. Off, a sticky window stays on the
Desktop it lives on and follows only KiwiDesk's own Spaces
there. A single window can be pinned the other way with
[`override_sticky_reach`](#override_sticky_reach). Inert on a macOS
without the window-management bridge. The Settings app has no row for
it.
:::

**Example:**

```lua
sticky.set_desktop_reach(true)
```

### sticky.set_liquid_glass

**Expects:** a boolean (default `true`).

**Does:** draws the on-window sticky mark as frosted, untinted
macOS 26 Liquid Glass; [`sticky.set_color`](#stickyset_color)
colors the glyph. Off, below macOS 26, or under Reduce
transparency, the glyph sits on a neutral plate. Settings writes this
through the one **Liquid Glass** switch
([kiwishelf.set_liquid_glass](#kiwishelfset_liquid_glass)).

The floating mark draws the same way, its glyph colored by
[`floating.set_color`](#floatingset_color). The mark wears the same
key-window rim as the bars.

**Example:**

```lua
sticky.set_liquid_glass(false)
```

### floating.set_mark

**Expects:** boolean (default `true`).

**Does:** shows or hides the on-window floating mark — the
`macwindow.on.rectangle` glyph at the top-right corner of a
floating window, including one in a floating-mode space: one
floated by `make_floating` or `toggle_floating`, by a
`float_rules` entry, or by KiwiDesk's own detection. A window
that floats only because its space is in floating mode gets no
mark. A window that is also
sticky carries both glyphs on one plate, the sticky one
outermost; on a window too narrow for both, the floating glyph
is left out. The mark draws as Liquid Glass under
[`sticky.set_liquid_glass`](#stickyset_liquid_glass).

**Example:**

```lua
floating.set_mark(false)
```

### floating.set_color

**Expects:** a hex color string `#RRGGBB` or `#RRGGBBAA`, or an
empty string `""` for **Automatic** (default `""`).

**Does:** tints the floating mark — the on-window mark and the
Space Bar floating badge read this one value, as
[`sticky.set_color`](#stickyset_color) describes for sticky. On
a window that is both sticky and floating, each glyph takes its
own color and the glass stays untinted. `""`
is Automatic; any non-empty value must parse as a hex color.

**Example:**

```lua
floating.set_color("#8E5DE0")
```

### Retired pocket verbs

`pocket.set_capacity` is retired →
[`kiwishelf.set_pocket_visibility`](#kiwishelfset_pocket_visibility).
A call in `init.lua` is reported in Config Issues, naming the
replacement; over the CLI it fails with `pocket.set_capacity was
retired — use kiwishelf.set_pocket_visibility`. An `init.lua` that
never called it showed the pocket as `"one"` did and now takes
`"always"`; add `kiwishelf.set_pocket_visibility("hidden")` to keep
it out of sight.

### pocket.toggle_list

**Expects:** nothing.

**Does:** opens the [pocket](#pocket)'s list on the active Space's
screen, or closes the one open. The pocket comes up at
[`kiwishelf.set_pocket_edge`](#kiwishelfset_pocket_edge) and
[`kiwishelf.set_pocket_position`](#kiwishelfset_pocket_position) and
the list grows out of it, under any
[`kiwishelf.set_pocket_visibility`](#kiwishelfset_pocket_visibility),
and no bar shows or moves. The list is the one a click on the pocket opens, with
[`pocket_app`](#pocket_app)'s windows under **Pocket Keys**, its first
window row selected: the up and down arrows move, Return takes that
window out, and Esc closes the list, as does any other key. An empty
pocket shows how a window goes in. It refuses with a pill while
KiwiShelf stands down for a window filling the screen. Bound to `⌃⌥⌘P`
by default.

A maximized window does not refuse it: the list opens over the
window. Only a full-screen window or a presentation does.

**Example:**

```lua
KiwiDesk.bind("control+option+command+p", function()
    pocket.toggle_list()
end)
```

### pocket.set_color

**Expects:** a hex color string `#RRGGBB` or `#RRGGBBAA`, or an
empty string `""` for **Automatic** (default `""`).

**Does:** fills the pocket of the [pocket](#pocket) mark and of
the Space Bar pocket badge, opaque, an alpha ignored; the kiwis
stay green and lose their outline. The pocket's outline takes the
color too, and the dashed stitch a legible auto-contrast black or
white, as [`sticky.set_color`](#stickyset_color)'s glyph does.
Each bundled palette sets its own pocket color. Neither the
mark's plate nor the badge's disc takes the color: the disc keeps
the count-badge fill. `""` is Automatic: the mark's pocket and
its outline take the label color, black in light mode and white in
dark, and the badge's pocket the disc's auto-contrast ink. Any
non-empty value must parse as a hex color.

Under Automatic too, the kiwis draw no outline.

**Example:**

```lua
pocket.set_color("#E8A33D")  -- an amber pocket
pocket.set_color("")          -- back to Automatic
```

## Launching Apps

### focus_or_spawn

Renamed from `pull_or_spawn`, which is now refused with a Config
Issue naming this verb. A shortcut made in Settings is updated for
you; a call in your `init.lua` needs the new name.

**Expects:** an app bundle identifier (e.g. `com.apple.safari`).
See [Finding a bundle identifier](#finding-a-bundle-identifier).

**Does:** if the app is already running, focuses its window; if
not, launches a new instance. Matching and launching are keyed
on the bundle id, so it finds apps anywhere on disk (Finder,
apps outside `/Applications`) regardless of system language.

Pressing again while one of the app's windows is focused
advances to the app's **next** window — space order (the order
spaces were created, as the Space Bar lists them), then slot
order within a space, wrapping around. With a single window a
repeat press changes nothing. The ring includes the app's
windows on other macOS Desktops, each at the rank it holds in
its Space's row; cycling onto one switches to that Desktop and
focuses it. It switches as [`focus_desktop`](#focus_desktop)
does; on a Mac where KiwiDesk cannot switch Desktops
the ring is the windows KiwiDesk currently tracks, see
[Accepted limitations](accepted-limitations.md).

If the app has **nothing on screen** — typically every window
minimized — the shortcut restores exactly one and brings the app
forward: the window you minimized most recently; when KiwiDesk
was not running to see the minimize there is no such record and
the app's own window order decides. While any window is still
visible, minimized windows are left alone. A window up on
another macOS Desktop counts: the shortcut switches to that
Desktop and focuses it instead of un-parking anything, and the
restore runs only when nothing is up anywhere. Where KiwiDesk
cannot switch Desktops, or where the per-Desktop window list cannot be
read, other Desktops are not consulted — see
[Accepted limitations](accepted-limitations.md).

A first press focuses the app window you used **most recently**
among the ones KiwiDesk is tracking — its windows on the
Desktops on screen — switching to its Space. Right after
KiwiDesk starts, before you have used any of them, it takes the
app's own focused window, else the first in the cycle order
above. A window on another Desktop is reached only when the app
has none on the Desktops on screen, as described above.

If the app is running with **no window at all** — you closed
its last one and it stayed open, as Safari does — the shortcut
asks it for a new window, the same as clicking it in the Dock.

**Example:**

```lua
KiwiDesk.bind("ctrl+return", function()
    KiwiDesk.focus_or_spawn("com.apple.safari")
end)
```

### spawn_new

**Expects:** an app bundle identifier (e.g. `com.apple.Terminal`).
See [Finding a bundle identifier](#finding-a-bundle-identifier).

**Does:** always launches a new instance of the app, even if one
is already running. Matching is keyed on the bundle id, like
`focus_or_spawn`.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+return", function()
    KiwiDesk.spawn_new("com.apple.Terminal")
end)
```

Both launch verbs are also reachable from the Settings app, from
the per-row menu of an Open applications shortcut: *Open or Focus*
(`focus_or_spawn`, the default) or *Open New* (`spawn_new`).

### open_in_background

**Expects:** an app bundle identifier (e.g. `com.apple.Notes`)
and, optionally, a Space id and a macOS Desktop number. See
[Finding a bundle identifier](#finding-a-bundle-identifier).

**Does:** opens an app without taking the focus from the window
you are in, the way `open -g` does. If the app is not running, it
is launched; if it is running with no window, it is asked for
one, as a Dock click would; if it has a window anywhere, up,
minimized or on another Desktop, nothing happens. Its new window
tiles into the Space you are in, or into its
[app rule](#app_rules)'s Space without taking you there, and the
layout makes room for it.

With a Space named, the app's windows go into that Space instead,
ahead of its app rule, and KiwiDesk switches nothing: you stay
where you are and find them there. A Space that does not exist is
refused, and so is the call when the app already has a window,
since nothing would move.

With a Desktop named, each window the app opens is sent to that
Desktop as soon as it appears, as
[`move_to_desktop`](#move_to_desktop) would send it, and a Space
named with it is the Space it joins there. You stay on the Desktop
you are on. This needs the Desktop bridge.
Without it, for a Desktop that does not exist or one a screen is
already showing (name its Space instead), or for a Space that lays
out on another screen, the call is refused before anything opens.
A move only the window itself can turn down, such as one onto
another screen that macOS refuses, is noted in the log, and the
window stays where it opened. A full-screen window, or one your
Pocket key claims, is not sent. To name
a Desktop without a Space, pass `nil` for the Space (`""` on the
command line).

A click on the app, or [`focus_or_spawn`](#focus_or_spawn) naming
it, ends the Space or Desktop it was sent to, so a window you open
of it yourself lands where you are.

Some apps, Electron ones among them, bring themselves forward on
launch anyway. KiwiDesk hands the focus back to the window it was
taken from, once per app, within 10 seconds of the call. If the
app takes the focus a second time, it keeps it. A click on the app
or its Dock icon keeps the focus there; a switch to the app by
keyboard (⌘Tab) within those 10 seconds is handed back once too.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+m", function()
    KiwiDesk.open_in_background("com.apple.Music")
end)
-- Mail opens in Space 3, out of the way.
KiwiDesk.open_in_background("com.apple.mail", "3")
-- Music opens on Desktop 2, which you are not looking at.
KiwiDesk.open_in_background("com.apple.Music", nil, 2)
```


### gather

**Expects:** an app bundle identifier (e.g. `com.apple.Notes`).
See [Finding a bundle identifier](#finding-a-bundle-identifier).

**Does:** moves every window of the app into the Space you are
on, in the order the Space Bar lists them, after the windows
already there. Floating windows stay floating and sticky windows
stay sticky; a window in native full screen keeps its own Space.
It never launches the app: with no window to move, it does nothing
and reports an error.

:::unreleased
Windows on a macOS Desktop no screen shows stay there. When every
window outside this Space is on one, a refusal on the focused window
says so. To send a window to another Desktop, use
[move_to_desktop](#move_to_desktop).
:::

**Example:**

```lua
KiwiDesk.bind("ctrl+shift+return", function()
    KiwiDesk.gather("com.apple.Notes")
end)
```

It is the third choice, *Gather Windows*, in the **Action** menu
of an Open applications shortcut in Settings.

### move_here

**Expects:** an app bundle identifier (e.g. `com.apple.Notes`),
then optionally a piece of window title. See [Finding a bundle
identifier](#finding-a-bundle-identifier).

**Does:** moves one window of the app into the Space you are on
and focuses it: the open window you focused most recently that is
not in this Space yet, and only once none is left, a minimized
one. Press it again for the next. The app's other windows stay where they are; to move
them all, use [gather](#gather).

With a title, only windows whose title contains it count,
ignoring case and accents, so `"Inbox"` keeps finding Mail's
window as its message count changes.

- A window in native full screen is skipped. When nothing else is
  left, a refusal says the window can't be moved here.
- Every matching window already here, or a title no window has,
  shows a refusal on the focused window and moves nothing. A
  sticky window shown here counts as here.
- A hidden app is unhidden, and the window it brings back
  focused moves here — with a title, only if it matches.
- An app with no window at all is opened, the same as
  [focus_or_spawn](#focus_or_spawn).

:::unreleased
A window on a macOS Desktop no screen shows, minimized or not, stays
there. When no other window is left to move, a refusal says so, and
the app is not opened. A hidden app's window moves only if its
Desktop was shown when you pressed the key.

Picture-in-picture and other extra windows never count, open or
minimized: an app with nothing else is opened.
:::

**Example:**

```lua
KiwiDesk.bind("ctrl+shift+n", function()
    KiwiDesk.move_here("com.apple.Notes")
end)
KiwiDesk.bind("ctrl+shift+i", function()
    KiwiDesk.move_here("com.apple.mail", "Inbox")
end)
```

### run_shortcut

**Expects:** the name of one of your Apple Shortcuts, exactly as
the Shortcuts app lists it (`shortcuts list` in Terminal prints
every name).

**Does:** runs that shortcut, as `shortcuts run` does, without
waiting for it to finish. A name with spaces or quotes runs as
written. Pressing the key again while the same shortcut is still
running does nothing; after two minutes KiwiDesk stops waiting on
a run, and the key starts the shortcut again.

- A name the Shortcuts app does not list — renamed or deleted —
  is refused with a pill naming it. KiwiDesk checks the list as it
  is at the press, so a shortcut made a moment ago runs. If the
  list cannot be read, the shortcut runs and the Shortcuts app
  answers for it.
- In Settings, **Shortcut…** beside **App…** and **Lua…** in a
  key sequence's or a gesture's action picker, and **Choose
  shortcut…** in Shortcuts ▸ Personal ▸ **Apple Shortcuts**, pick
  one from the list. A key whose shortcut has gone is marked on the
  Apple Shortcuts card and in a key sequence.
- A keyboard shortcut set in the Shortcuts app itself is not
  checked for conflicts: if KiwiDesk binds the same keys,
  KiwiDesk's binding wins and the shortcut does not run (measured
  on macOS 27.2.1, #3526).

A shortcut that could not be started is refused, with the reason
in the message.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+m", function()
    KiwiDesk.run_shortcut("Start Meeting")
end)
```

## User Interface

### kiwihub.show

**Expects:** a side: `"windows"`, `"shortcuts"` or `"view"`.

:::unreleased
`"spaces"` opens KiwiHub on its Spaces side. The side's old name,
`"desktops"`, is refused, here and in
[`kiwihub.set_side`](#kiwihubset_side) and
[`kiwihub.set_side_order`](#kiwihubset_side_order): the message names
`"spaces"`. KiwiDesk updates your saved side settings, and each saved
shortcut or gesture that runs exactly `kiwihub.show("desktops")`.
Change the name yourself in `init.lua` and in any other script.

`"clipboard"` opens the clipboard history.
:::

**Does:** opens **KiwiHub** on that side, switches to it from
another side, or closes KiwiHub when it already shows that side.
Over the CLI it is `kiwidesk kiwihub.show windows`; any other side
is refused, naming the sides it takes.

The `"shortcuts"` side is the read-only **shortcuts panel** — a
live glance at the active layer's bindings.

- Typing narrows the list by name, the matched letters in bold.
- **↑** **↓** and **Page Up** / **Page Down** scroll the list;
  **Return** runs nothing.
- **⌘,** or **Edit in Settings…** opens Shortcuts.

A list too long for one column above the screen's bottom splits
into as many columns as the screen holds, up to three, read down
each column in turn, the earlier columns never shorter, with
**Unavailable shortcuts** across the whole panel below them while
a search matches it. A section may go on in the next column
under its title again. The panel's width and its columns are set
when the side opens; typing moves rows between the same columns
and changes only the height. The columns scroll together.

The panel also lists every bound [gesture](#gesture-actions), once
each. A gesture whose action has a row is a badge on that row: the
most specific first — a trackpad gesture before a mouse one, then
the fewest keys, then a swipe before other gestures, then the
fewest fingers — and the rest behind **+N**, which names them on
hover. Every other gesture is a row under **Gestures**. Typing a
gesture's name finds its row and brings that badge to the front.

:::unreleased
A gesture that opens a [side turned off](#kiwihubset_side) is not
listed.
:::

Gestures that run the same action share one row under
**Gestures**, wearing each badge.

The `"windows"` side is the **window switcher**, its field at
Spotlight's height on the screen under the pointer. It lists your
windows, save the one you are in: open windows
first, most recently used first, including those up on another
macOS Desktop, then minimized windows, then one row per hidden
app. Typing narrows the list by app name, then by title. While a
[KiwiVision lens](#kiwivisiondefine_lens) is on, the rows of the
lens's apps come first and every other app's follow under **Other
apps**, while you type too. Moving the mouse over a row selects it.

:::unreleased
Picture-in-picture videos, mini players and other extra windows that
have a title are under **More windows**, a closed section after the
open windows. Each time KiwiHub opens the section is closed, unless there
is nothing else to list. Typing finds its windows by app name or title,
after the open windows. A minimized extra window is under
**Minimized**, and one on a macOS Desktop no screen shows is not listed.
**⇧Return** and **⌥Return** are refused on extra windows, and the
Spaces side moves none.

A window under **More windows** gives its app no strip tile and no
count. An app whose only window is an extra one is still listed under
**Applications**, marked **Reopen**. A
[KiwiHub window rule](#kiwihubset_window_rule--kiwihubremove_window_rule)
puts a window in the list or under **More windows**, or leaves it out.
:::

On a screen split into areas, KiwiHub opens centred over the area
under the pointer, and that area is "here" on every side: Move here
files into the Space it shows, Swap here's "yours" is that Space's
focused window, and the View side's Layout line acts on that Space.
An unsplit screen is one area.

A window in the [pocket](#pocket) is listed after the hidden apps,
under **Pocket**.

:::unreleased
One in the pocket of another macOS Desktop is listed with that
Desktop's windows instead.
:::

- **Return** goes to the selected window, switching Space or
  Desktop as needed; on a minimized window it brings it back, on a
  hidden app it unhides it.
- **⇧Return** moves the window into the Space you are on instead,
  as [move_here](#move_here) does.
- **⌘1** … **⌘9** pick one of the first nine results.

- **⌘Return** (or a ⌘-click) opens a new window of the selected
  row's app, or of the strip's app on its tile, in that app's App
  Rule Space, else in the Space you are on.

- **⌘Q** quits the selected row's app, **⌘H** hides it, or shows a
  hidden app without going to it, and **⌘W** closes the selected
  window ([#3951](https://github.com/KiwiCanopy/KiwiDesk/issues/3951)).
  KiwiHub stays open, and the selection moves to the next row once
  its own row goes. On a strip tile with no row, ⌘Q and ⌘H act on
  the tile's app. They act with ⌘ still held from ⌘⇥, and a held
  key acts once. An app or window still there after about two
  seconds, often because it asks about unsaved work, is marked in
  the list, and **Return** goes to it; KiwiDesk never forces a
  quit. Finder cannot be quit, KiwiDesk can be neither quit nor
  hidden here, and a hidden app's windows cannot be closed. **⌘W**
  also closes a window on a Desktop no screen shows, without going
  there; one KiwiDesk has not seen on screen since it started is
  closed from its Desktop.

:::unreleased
- **⌘M** minimizes the selected window, or brings a minimized one back
  without going to it. A full-screen window, and one on a Desktop no
  screen shows, cannot be minimized from here.
:::

A window in native full screen is listed, and **Return** shows it
on its own full-screen Space
([#2939](https://github.com/KiwiCanopy/KiwiDesk/issues/2939)).
One already full screen on a Space no screen showed when KiwiDesk
started is listed by its app's name
([#2949](https://github.com/KiwiCanopy/KiwiDesk/issues/2949)), and
picking it brings the app forward
([accepted limitations](accepted-limitations.md)).

**⌥Return** (or **⇧⌥Return**, or an ⌥-click) swaps the selected
window with yours, as [swap_here](#swap_here) does, and **⌥⌘1** …
**⌥⌘9** (or **⇧⌥⌘1** …) swap one of the first nine. Yours is
the window focused on
the screen KiwiHub opened on, else the focused window. A hidden app
and a pocketed window are refused. A refused swap or Move here keeps
KiwiHub open, with the refusal sound where that is on.

:::unreleased
A window on a macOS Desktop no screen shows, minimized or not, stays
there: **⇧Return** and **⌥Return** are refused, and its row says which
Desktop it is on. **Return** goes to it.
:::

A minimized window swaps by trading places with yours: it comes
back from the Dock into your place, and yours is minimized. It is
refused when it would float or when yours floats. Where yours
cannot be minimized, or is no longer here when the window comes
back, the window comes back as Move here would bring it, and yours
stays.

**↑** on the first row selects the last, and **↓** on the last
selects the first. Holding the key down stops at the end instead,
so the list never runs past it; press again to go round. **Page
Up** and **Page Down** stop at the ends.

Under the field sits the **app strip**, shown from the first step
off **All** until KiwiHub closes or you switch to another side,
**All** included; KiwiHub opens
on the list alone, and typing alone never shows it: under a query,
**←** or **→** brings it in on an app with a match.

The strip holds **All** first, then one tile per app with a window
in the list, the app you are in first, then most recently used,
with a count on an app with two windows or more. **←** and **→**
move along it and a click picks a tile; the list then holds that
app's windows alone, its most recent window selected. Typing puts a
strip already shown back on **All** and dims each app with no
match; **←** and **→** then step through the apps with a match,
never the text, and narrow the matches to that app.
[kiwihub.show_last_app](#kiwihubshow_last_app) opens this side with
the strip on the app of the window you used last.

Under a query on **All**, below the windows, **Applications** lists
up to five apps whose name matches, installed or running, with no
window in the list, each marked with what **Return** does:
**Launch**, or **Reopen** for a running app. **Return** (or a
click) opens the app, or has a running one open a window; the ⌘
digits count on through these rows, and **⇧Return** and
**⌥Return** do nothing on them. Where nothing on **All** matches,
the list says **No Results**.

With nothing typed, the window you are in sits greyed at the top
of **All** and of its app's tile, marked **Current window**. It is
never a row you pick: the arrows, the digits and search skip it.

A modifier still held from the shortcut that opened KiwiHub, or
from a step of `kiwihub.show_last_app`, counts for nothing until
you let it go: **Return** under the **⌥** of **⌥⇥** jumps. A **⌘**
still held does count for **⌘1–9**, so **⌘⇥** then **1** jumps to the
first row.

:::unreleased
With **⌥⌘** held from the shortcut, **1** jumps there too.
:::

Letting go of the shortcut that ran `kiwihub.show_last_app`
[switches](#kiwihubshow_last_app).

The `"view"` side is the **view picker**, up to three lines in one
panel, the current item on each marked ✓.

- **Layout** — a tile per layout for the Space shown on the screen
  under the pointer, greyed where there is none; Return applies it
  like `set_mode` for that Space.
- **Profile** — one per saved profile; one that cannot load is
  greyed. Return loads it like `load_profile`. The line ends in
  **Save as New Profile…**: Return turns the search field into a
  name field, and Return again saves the current arrangement under
  that name like `save_profile`, which hands it the connected
  screen setup; a taken name saves beside it rather than over it. Esc
  goes back to picking, and ⌘1–9 and ↓ skip the chip.
- **KiwiVision** — Default, which turns
  [KiwiVision](#kiwivisiontoggle) on with no lens, then one item
  per lens, which turns that lens on. Picking the item already on
  turns KiwiVision off. A lens with no apps is left out until it
  has some, and one the live profile leaves out is greyed "Not in
  Studio". The line ends in **New Lens…**, which opens Settings ▸
  KiwiVision ready to name a lens; ⌘1–9 and ↓ skip it, and a
  Lua-owned setup greys it.

The **Profile** line, **Save as New Profile…** with it, shows only
while two or more profiles are saved; **↑** and **↓** then step from
Layout to KiwiVision.

Keys on this side:

- **←** and **→**, or moving the mouse over an item, move along a
  line; **↑** and **↓** move between lines and keep the position,
  clamped to a shorter line. A line longer than the panel scrolls
  sideways.

- Typing narrows every line, dimming the rest, and selects
  the first match.
- **Return** applies the selected item and closes KiwiHub.
  **⌘1** … **⌘9** apply the line's items by position, counted
  among the matches while you type; holding **⌘** shows the
  numbers.
- **⌘,** opens the Settings page of the line the selection is on;
  **⌘S** keeps the layouts in the profile, as Keep in a Space's
  Layout menu does.

Past the end of a line, **←** and **→** go round to its other end,
and past the last line **↓** comes back to the first, **↑** the
other way. Holding the key down stops at the end instead.

The **Spaces** side is the fourth, after View. The menu bar's **Show
Spaces in KiwiHub** row opens it too. The side is seeded on **⌃⌥O**,
and **Shortcuts ▸ Built-in ▸ Show & hide ▸ KiwiHub** lists the row to
rebind or clear.
While KiwiHub has the keyboard, a modifier tap whose Shortcuts row
opens one of its sides works as that side's shortcut, so a ⌘⌘ set
to the Spaces side closes it; a tap bound in `init.lua`, and every
other modifier tap, does nothing there, or while another KiwiDesk
panel has the keyboard.

:::unreleased
The Spaces side shows one column per screen, left to right: the Spaces
on the macOS Desktop that screen shows, with their windows. Windows
on other Desktops are not listed; the window switcher lists them. A
window in macOS full screen is listed in its Space. While a
full-screen app is in front, its screen's column shows the Desktop
behind it, and going to a Space there switches to that Desktop. A
window no Space holds is listed under **Not in a Space yet**, which
nothing can be moved into.

Above the screens stand your [lineups](#define_lineup--delete_lineup),
with a check on the one your screens show now. Lineups for another
number of screens are left out. One whose Spaces have all left their
areas comes last, dimmed, with `No Space to show`. With no lineup for
your screens there is no strip.

- **⌘→** and **⌘←** select the next and the previous lineup, from the
  one shown now, and outline its Spaces below. **Return** shows it, as
  [`focus_lineup`](#focus_lineup--focus_lineup_next--focus_lineup_previous--focus_lineup_last)
  does, and closes KiwiHub; until then nothing on your screens
  changes. Without a lineup that can show, both move the cursor in the
  search field.
- **⌘1** … **⌘9** show one of the first nine at once, and a click shows
  the one you click. Holding **⌘** shows the numbers.
- Let go of the **⌃⌥** of **⌃⌥O** first. With the default shortcuts
  **⌃⌥⌘→** goes to the next Space, and **⌃⌥⌘1** moves your window to
  Space 1 and follows it.
- **⌘S** adds a selected temporary lineup, one with an hourglass, to
  the profile with its Spaces. KiwiHub stays open on it under its new
  name.
- **↑** from a screen's top Space selects the strip too. There **←**
  and **→** step, **↓** and **↑** go back to the Spaces, and
  **Escape** returns to where you were. Typing leaves the strip and
  searches.
- While windows ride along, clicks, **⌘←**, **⌘→** and **⌘1** … **⌘9**
  leave the strip alone. While a lineup is
  selected, **⌘Q**, **⌘H**, **⌘W** and **⌘M** do nothing.
:::

- **↑** **↓** **←** **→** choose a Space; **Return** goes there,
  **⇧Return** moves your window there, **⌃Return** moves it and
  follows.
- **⌘↓** opens the Space to choose a window, **⌘↑** goes back.
  Inside, **Return** jumps to the window, **⇧Return** moves it to
  the Space KiwiHub's screen shows and **⌥Return** swaps it with
  yours there.

- Inside a Space, **⌘Q**, **⌘H** and **⌘W** quit, hide or close
  as on the window switcher. They do nothing while a Space is
  selected, or while windows ride along.

  :::unreleased
  **⌘M** minimizes there too, as on the window switcher.
  :::

- **⌘Return** picks the window up, or puts it back; picked
  windows ride along while you choose another Space, and
  **Return** drops them there, **⌃Return** drops them and follows
  the first. A full-screen window cannot be picked up.
- A click does what **Return** does on what you clicked: on a
  Space it goes there, on a window's icon it jumps to the window,
  and while windows ride along it drops them there. **⇧**-click
  moves, **⌥**-click swaps, **⌘**-click picks up. A double click
  acts once. Dragging an icon onto a Space moves it, and you stay.
- Typing finds windows by app and title; matches move to the
  front of their Space and the rest dim.
- **Escape** steps back: the picked windows, the open Space, the
  typing, then KiwiHub.

macOS ships **⌃Return** as **Show contextual menu**, which takes
the press before an app sees it. While the Spaces side has the
keyboard, KiwiDesk takes **⌃Return** first, so both of its
follows work and System Settings stays as it is. The footer
names the follow beside **⇧Return**'s move; where the footer runs
short it shows as a **⌃** key, which holding **⌃** lights.

:::unreleased
**⌃⌘Return** on a Space moves your window there and shows a lineup
that holds the Space, as
[`move_to_space_and_follow_lineup`](#move_to_space_and_follow_lineup)
does; while windows ride along it drops them there and shows it.
Holding **⌃⌘** names the lineup in the footer. A Space in no lineup for
your screens refuses, and nothing moves; where no lineup can show, the
key does nothing.

**⌃⌘1** … **⌃⌘9** do the same with the lineup of that number on the
strip. Where two or more lineups hold the Space, holding **⌃⌘** shows
their numbers. A lineup without the Space refuses.

Past the panel's width the columns scroll sideways, and past its
height each column scrolls down. **↑** **↓** walk one screen's
Spaces, and **←** **→** step to the neighbouring screen. On a screen
split into areas, the column lists its Spaces under each area's
name, each area marking the Space it shows, with **Not in a Space
yet** last.

A move on this side stays on the Desktops your screens show. While
a full-screen app is in front, the windows of the Desktop behind it
are listed, but a move is refused with
`Windows on another Desktop can’t be moved here`. To send a window to
another Desktop, use [`move_to_desktop`](#move_to_desktop).
:::

While anything is typed, the arrows land only on what matches, and
when the selected Space stops matching the selection moves to the
first match; typing never switches, **Return** does. While nothing
matches, the arrows, **⌘↓** and **Return**, with or without **⇧**
or **⌃**, do nothing, and a click still acts. While windows ride
along, the arrows reach every Space again and no Space dims; typing
while they ride along searches again until the next pick-up, and
**Escape** clears that typing before it puts the windows back.

**Tab** reaches it from View, and **⇧Tab** from Windows.

:::unreleased
While the clipboard history is on, **⇧Tab** from Windows reaches the
clipboard history instead, unless you changed the order.
:::

On every side:

- **Tab** steps to the next side and **⇧Tab** to the one before —
  in the switch's order and wrapping — clearing the typing.
- **Escape** clears the typing, then closes KiwiHub; **⌘W**, a
  click elsewhere or another app taking the keyboard close it too.

On the window switcher and the Spaces side **⌘W** closes a window
instead, and KiwiHub stays open when a quit, hide or close
hands the keyboard to another app.

The switch at the end of the field shows each side's own key,
read from your shortcuts.

Each key shows in place of its side's title: every side's while
you hold **⌘**, one side's while you point at it.

Seeded on **⌃⌥J** (windows), **⌃⌥K** (shortcuts, in every layer
you create too) and **⌃⌥L** (view), and offered under
**Shortcuts ▸ Built-in ▸ Show & hide ▸ KiwiHub**, where you can
rebind or clear
each per layer.

**Example:**

```lua
KiwiDesk.bind("alt+space", function()
    kiwihub.show("windows")
end)
```

:::unreleased
The `"clipboard"` side is your **clipboard history**: what you copied,
newest first, encrypted on this Mac. It is off until you turn it on in
Settings ▸ KiwiHub or with
[`clipboard.switch_history`](#clipboardswitch_history), and refused
while it is off. The side is seeded on
**⌃⌥B**, which goes to macOS and other apps while the history is off.
:::

### kiwihub.show_last_app

**Expects:** nothing.

**Does:** opens KiwiHub's window switcher with its app strip on
the app of the window you used last, that window selected — while
a [KiwiVision lens](#kiwivisiondefine_lens) is on too — so
**Return** goes back to it. It switches to the window switcher from
another side. Pressed again while the window switcher is up, it
steps the app strip to the next app, as **→** does, and the same
key with **⇧** steps back (**⇧⌥⇥** by default); **Esc** closes
KiwiHub.
It is bound to `⌥⇥` by default, listed under Shortcuts ▸ Built-in ▸
Show & hide ▸ KiwiHub as **Show recent apps**.
Over the CLI it is `kiwidesk kiwihub.show_last_app`.

Letting go of the shortcut's modifiers switches to the selected
window, as macOS's **⌘⇥** does; with several, once the last one is
let go. With nothing selected it closes KiwiHub. A quick press
switches without showing KiwiHub.

:::unreleased
On the line of **More windows** letting go opens the section instead,
and KiwiHub stays open. On an extra window, or a dialog, panel or popup
a rule lists, letting go closes KiwiHub, unless you typed to find it, an
arrow key selected it, or the strip stands on its app and the window is
not under **More windows**.
:::

KiwiHub stays open, and **Return** switches:

- after **⌘Q**, **⌘H**, **⌘W**, a refused pick, a switch to another
  side or a click that picks no window;
- where the call holds no modifier (a bare key, a modifier tap, a key
  sequence, the CLI);
- where KiwiHub was already open.

:::unreleased
It stays open after **⌘M** too.
:::

```lua
KiwiDesk.bind("ctrl+alt+y", function()
    kiwihub.show_last_app()
end)
```

### kiwihub.set_key

**Expects:** a built-in KiwiHub key — `"up"`, `"down"`,
`"page_up"`, `"page_down"`, `"left"` or `"right"` — and a combo
string; no combo, or `""`, clears it.

**Does:** makes the combo a second key for that built-in key
while KiwiHub is open: `"down"` moves the selection down as **↓**
does, `"page_down"` a page as **Page Down** does. `"left"` and
`"right"` move only where **←** and **→** do;
elsewhere their combo types into the search field. The built-in
keys keep working, holding **⇧** with a combo moves as with the
arrows, and the combo does nothing outside KiwiHub. While the
field names a profile, every combo types. A KiwiDesk shortcut on
the same combo runs instead.

Refused, naming the reason: a combo it cannot read; one without
**ctrl** or **cmd**; one with **hyper**; **Return**, **Enter**,
**Escape**, **Tab**, an arrow or a page key under any modifier;
**cmd** with a digit or with **S**, **,**, **W**, **A**, **C**,
**V**, **X** or **Z**; and a combo already set for another key.

**cmd+Q** and **cmd+H** are refused too, since KiwiHub quits and
hides with them; a config that sets one gets a Config Issues entry
naming the key.

:::unreleased
So are **cmd+M**, which minimizes with it, and **cmd+D** and
**cmd+Delete**, which act on a copied item on the Clipboard side.
:::

The combos for `"up"`, `"down"`, `"page_up"` and `"page_down"`
also scroll an open [key sequence](#define_sequence)'s panel, as
the arrows and page keys do, unless a step key takes the combo.

The combos for `"up"` and `"down"` also walk the Pocket's list
that [`pocket.toggle_list`](#pockettoggle_list) opens, as **↑**
and **↓** do.

More keys name the Spaces side's own presses:
`"open_space"` (**⌘↓**), `"leave_space"` (**⌘↑**), `"pick_up"`
(**⌘Return**) and `"follow"` (**⌃Return**); their combos act on
that side alone.

:::unreleased
So does `"follow_lineup"` (**⌃⌘Return**).
:::

The keys are the Mac's, not a profile's. Lua-only: no Settings
row shows them.

**Example:**

```lua
kiwihub.set_key("down", "ctrl+n")
kiwihub.set_key("up", "ctrl+p")
kiwihub.set_key("page_down", "ctrl+d")
kiwihub.set_key("page_up", "ctrl+u")
```

:::unreleased
### kiwihub.set_side

**Expects:** a side — `"windows"`, `"shortcuts"`, `"view"` or
`"spaces"` — and `true` or `false`. `"clipboard"` is refused: turn
the clipboard history on or off with
[`clipboard.switch_history`](#clipboardswitch_history) or in
Settings ▸ KiwiHub.

**Does:** turns that side of KiwiHub on or off. A side that is off
leaves KiwiHub, and [`kiwihub.show`](#kiwihubshow) refuses it. With
`"windows"` off,
[`kiwihub.show_last_app`](#kiwihubshow_last_app) is refused too. At
least one side besides `"clipboard"` stays on, so turning off the last
of those is refused.

The shortcut of a side that is off goes back to macOS and other
apps, **⌘⇥** included, and returns when you turn the side on. A
shortcut that `init.lua` binds with `bind` or `define_layer` stays
KiwiDesk's, so remove that line as well. A gesture that opens the
side stays KiwiDesk's too and does nothing while the side is off. So
does such a step of a key sequence, while its other steps still work.

The sides are the Mac's, not a profile's. Settings ▸ KiwiHub turns
them on and off too.

**Example:**

```lua
kiwihub.set_side("view", false)
```

### kiwihub.set_side_order

**Expects:** one or more sides, as a table or one per argument, each
once.

**Does:** sets the order **Tab** steps through KiwiHub's sides. A
side you leave out follows the ones you name; no side at all
restores the default order. `"clipboard"` takes a place here too, on
or off. In Settings ▸ KiwiHub you drag them.

**Example:**

```lua
kiwihub.set_side_order({ "spaces", "windows" })
```

### kiwihub.set_space_parts

**Expects:** any of `"icon"` and `"layout"`, as a table or one per
argument, each once.

**Does:** sets what a Space's row on KiwiHub's Spaces side shows
before the Space's ID: `"icon"` the Space's own
[icon](#set_space_icon), `"layout"` the symbol of its layout. The
ID always shows, so an empty table, or nothing, leaves it alone.
The default is `"icon"`. The order you name them in changes nothing:
the layout symbol comes first, then the icon.

A Space without an icon shows none.
[`get_settings`](#get_settings) lists the parts only while they
differ from the default. The parts are the Mac's, not a profile's.
Settings ▸ KiwiHub ▸ Spaces in KiwiHub switches them too.

**Example:**

```lua
kiwihub.set_space_parts({ "icon", "layout" })
```

### kiwihub.set_window_rule / kiwihub.remove_window_rule

**Expects:** an app's bundle id, or its process name where it has
none; for `set_window_rule` then `"list"`, `"more"` or
`"never"`; optionally a text the window's title contains.

**Does:** decides where the window switcher lists a window, if at all.

- `"list"` puts it in the list, such as a picture-in-picture video, and
  the app strip counts it. An extra window comes after the open windows.
- `"more"` puts it under **More windows**, the closed section, where
  typing still finds it. The app strip does not count it, an app with no
  other listed window has no tile, and letting go of
  [kiwihub.show_last_app](#kiwihubshow_last_app) jumps to it only where
  you typed to find it or an arrow key selected it.
- `"never"` leaves it out of the window switcher, and typing does not
  find it either. An app whose normal windows are all on `"never"` has
  no row under **Applications**.

Without a rule, the list is as [kiwihub.show](#kiwihubshow) describes.
The app's case does not matter; the title's does. A
rule with a title beats the app's rule without one, and between two
the longer title wins. A hidden app's row follows the rule without a
title, since KiwiDesk knows no titles there.

A rule with a title also reaches a dialog, a floating panel or a popup
whose title contains the text, such as a browser's screen sharing bar.
On `"list"` its row comes after the open windows. On `"list"` and
`"more"` you can jump to it, but Move here
and Swap here are refused, and
[kiwihub.show_last_app](#kiwihubshow_last_app) never takes it for the
window you used last. A rule without a title does not add one. A window with no title cannot be
listed this way, nor can one of an app KiwiDesk ignores, and one on a
macOS Desktop no screen shows is not found.

Some popups close when the switcher opens. Their row leaves the list if
you have not pressed or clicked anything yet. A row that stays leaves
when you pick it.

The greyed current window always shows. The rules change nothing on the
other sides.

`remove_window_rule` removes the one rule that has the same app and
title, and fails where there is none.
[`get_settings`](#get_settings) lists the rules. They are the Mac's,
not a profile's, and Settings has no row for them. A command changes
the running value only: from the CLI or an AI app,
[`keep_settings`](cli.md#raw-ipc-protocol) stores it.

**Example:**

```lua
kiwihub.set_window_rule("com.apple.finder", "more")
kiwihub.set_window_rule("org.mozilla.firefox", "list", "Picture-in-Picture")
kiwihub.remove_window_rule("com.apple.finder")
```

:::

:::unreleased
### space_overview.show

**Expects:** nothing.

**Does:** opens the **Space overview**, a picture of every Space with
its windows, or closes it when it is open. Every
screen shows its own Spaces, one below the other in the Space Bar's
order. Each Space shows its own bars as if you were on it: those set
to always show, and one that hides by itself where it shares an edge
with one of them.

- The arrows go from window to window. Past a Space's top or bottom,
  **↑** **↓** go to the next Space; past its left or right end, **←**
  **→** go to the next screen. **Return**, or a click on a window or a
  Space, goes there.
- Typing finds windows by app and title and shows how many match. The
  arrows, **Tab** and **⇧Tab** then go through the matches.
- **⌘Return**, or a click with **⌘**, picks up a window, or puts it back.
  **Return** then drops all you picked up behind the selected window, or
  into an empty Space, in the order you picked them; **⌃Return** drops
  them and goes there; **⌥Return** swaps a single one with the selected
  window. [`move_to_window`](#move_to_window) and [`swap`](#swap) do the
  same by command.
- Dragging a window to another one's edge puts it beside that window,
  onto its middle swaps the two, and beside the windows of a Space moves
  it into that Space. Hold it still for a moment and the Space makes room
  to show the result. Nothing moves before you let go.
- **⌘W** closes the selected window, **⌘Q** quits its app, **⌘H** hides
  the app and **⌘M** minimizes the window, as in KiwiHub. The overview
  stays open, and the line at the bottom shows these keys while **⌘** is
  held. They do nothing while windows are picked up.
- **⌘N** makes a temporary Space below the selected one and stays in the
  overview, where [`new_space`](#new_space) goes there.
- **⌃⌘Return** goes to the selected Space and shows a
  [lineup](#define_lineup--delete_lineup) that holds it, as
  [`focus_space_and_show_lineup`](#focus_space_and_show_lineup) does.
  Where several hold it, holding **⌃⌘** shows their KiwiHub numbers,
  and **⌃⌘1**–**⌃⌘9** pick one.
- **Escape** clears the typing, then puts back what you picked up, then
  closes the overview, as the same shortcut or a click beside the Spaces
  does.

Each window shows its app's icon and title, as far as the part of it in
sight has room, or a live preview of the window once KiwiDesk has
macOS's **Screen & System Audio Recording** permission. KiwiDesk offers
to ask for it the first time you open the overview without it; later,
**Show live previews…** (**⌘P**) at the bottom,
Settings ▸ KiwiHub ▸ Space overview and
[`space_overview.open_permission`](#space_overviewopen_permission) do.
The previews last only while the overview is open: KiwiDesk never
stores or sends them, and records no audio.

It is seeded on **⌃⌥⌘↑**, and Settings ▸ Shortcuts ▸ Show & hide ▸
KiwiDesk rebinds or clears it.

**Example:**

```lua
space_overview.show()
```

### space_overview.open_permission

**Expects:** nothing.

**Does:** opens the way to live window previews in the
[Space overview](#space_overviewshow): the first time macOS's own
request, later the **Screen & System Audio Recording** page in System
Settings. Only the user can allow it there. Where previews are already
on it opens nothing.

It answers `window_previews`, whose `allowed` says whether live previews
are on now, `opened` (`request`, `system_settings` or `none`) and a `note`
that says the same in words. [`get_config_status`](#get_config_status) tells whether they
are on without opening anything. It is refused while the config loads,
so call it from a shortcut, an event or the command line.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+cmd+i", function() space_overview.open_permission() end)
```

### space_overview.set_space_size

**Expects:** a number above 0 (macOS points) or `"NN%"`.

**Does:** sets how high a Space is in the Space overview. A percentage
is a share of the screen's height and clamps to 30–80%. Points clamp
to 100 and above and stop at the screen's height. The default is
`"50%"`. The next opening shows it. Settings has no row for it.

**Example:**

```lua
space_overview.set_space_size("60%")
```

### space_overview.set_show_names

**Expects:** `true` or `false`.

**Does:** shows or hides each Space's name in the Space overview.
Without names the Spaces stand closer together. The default is `true`.
The next opening shows it.

**Example:**

```lua
space_overview.set_show_names(false)
```

### space_overview.set_screens

**Expects:** `"all"` or `"pointer"`.

**Does:** sets which screens the Space overview covers: every one, the
default, or only the one under the pointer, with that screen's Spaces.
The next opening shows it.

**Example:**

```lua
space_overview.set_screens("pointer")
```
:::

### Retired panel verbs

`show_shortcuts`, `show_jump_to_window` and `show_layout_picker`
are retired for [kiwihub.show](#kiwihubshow). A call in
`init.lua` is reported in Config Issues, naming `kiwihub.show`;
over the CLI it fails with `<verb> was retired — use
kiwihub.show`. A shortcut made in Settings is updated for you.

### open_settings

**Expects:** nothing.

:::unreleased
Or a page: `"spaces"`, `"layout_defaults"`, `"screens"`, `"looks"`,
`"gaps_and_borders"`, `"bars"`, `"profiles"`, `"shortcuts"`,
`"mouse_and_trackpad"`, `"kiwihub"`, `"app_rules"`, `"kiwivision"`,
`"ai"`, `"general"` or `"mac_checklist"`. While Settings edits a
profile that is not active, a page it hides is refused.
:::

**Does:** opens the **Settings** window and brings it to the
front, the same as opening Settings from the menu bar. It never
closes the window, and unsaved edits are kept.

:::unreleased
With Settings already open, it stays on the page you are reading.
Otherwise it opens on the page you last visited since KiwiDesk
started, else Spaces.
:::

Seeded on **`⌃⌥,`** in the base layer and in every layer you
create in Settings.

Offered under **Shortcuts ▸ Built-in ▸ Show & hide ▸
KiwiDesk** ("Open Settings"), where you can rebind it per layer.

:::unreleased
Over the CLI it is `kiwidesk open_settings [page]`.
:::

**Example:**

```lua
-- A second chord beside the seeded one.
KiwiDesk.bind("ctrl+alt+shift+comma", function()
    KiwiDesk.open_settings()
end)
```

:::unreleased
### open_config_issues

**Expects:** nothing.

**Does:** opens the **Config Issues** window, as its row in the menu
bar does.

Over the CLI it is `kiwidesk open_config_issues`.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+shift+i", function()
    KiwiDesk.open_config_issues()
end)
```

### open_whats_new

**Expects:** an optional version string, such as `"6.4.0"`.

**Does:** opens the **What's new** window on that release, or on
the running one when none is given, as **What's new** at the
foot of General does. An update offer on screen, in its window
or the icon's popup, comes forward in the update window instead,
and so do release notes you have not read yet. A version the
window's release menu does not list fails, and so does any
version while KiwiDesk holds no notes for the release it is
running; the call starts reading them, so a retry once they
arrive works. A copy with no update feed fails.

The reply's `front` says what came forward: `release`,
`owed_notes` or `update_offer`.

Over the CLI it is `kiwidesk open_whats_new [version]`.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+shift+n", function()
    KiwiDesk.open_whats_new()
end)
```

### check_for_updates

**Expects:** nothing.

**Does:** checks for updates: the update window opens with what
it found, or says KiwiDesk is up to date. Installing stays in that
window. An update window you left open comes forward instead, and an
offer KiwiDesk still holds, in the icon's popup or closed while
it downloads or waits to be installed, opens in that window. With a
check already running and no such window, the call fails. A copy
Nix or another package manager updates fails, naming that manager, and so does a copy
with no update feed.

The reply's `result` is `checking`, or `window_fronted` when the
update window came forward.

Over the CLI it is `kiwidesk check_for_updates`.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+shift+u", function()
    KiwiDesk.check_for_updates()
end)
```
:::

:::unreleased
## Clipboard History

The commands of KiwiHub's clipboard history: everything Settings ▸
KiwiHub does with it. None of them asks before it deletes.

The settings are this Mac's own, never a profile's. Set from the
command line, a shortcut or a gesture, a value is saved at once; that is
refused while the history is off. A value that a line of `init.lua` sets
is not saved, and may be set while the history is off. It holds
until you choose another value, and comes back at the next load. It
applies on every Mac that shares the file, and **deletes there without
asking**.

### clipboard.switch_history

**Expects:** `true` or `false`.

**Does:** turns the clipboard history on or off, as Settings ▸ KiwiHub
does. **Off deletes the whole history, favorites included, and its
key.** This cannot be undone. An off that could not delete everything
is tried again by a second one and at the next launch; turning the
history on is refused until then.

It answers at once with what
[`clipboard.current`](#clipboardcurrent) reports, while the history
still opens or is still being deleted.

This, [`clear_history`](#clipboardclear_history),
[`use_default_settings`](#clipboarduse_default_settings) and
[`retry`](#clipboardretry) run only when you ask for them: from a
shortcut, a gesture, the command line or Settings. A line of `init.lua`
is refused, and so is a callback of `KiwiDesk.on` or `KiwiDesk.exec`,
which may not change the settings either. The file runs at every start
and every reload, on every Mac that shares it, and many events come with
each start: such a line would delete the history each time or start
recording on another Mac. A `kiwidesk` command started with
`KiwiDesk.exec` counts as the command line and is not refused.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+shift+b", function()
    clipboard.switch_history(true)
end)
```

### clipboard.clear_history

**Expects:** a range — `"last_hour"`, `"today"`,
`"today_and_yesterday"`, `"all"` or `"custom"` — and optionally whether
favorites go too (`false` by default). `"custom"` also needs the first
and the last day as `"YYYY-MM-DD"`, both whole and in this Mac's time
zone.

**Does:** **deletes every item copied in that range**. This cannot be
undone. Favorites stay unless you include them. It answers before the
items are gone; `last_clear` in
[`clipboard.current`](#clipboardcurrent) says how it went. It is
refused while the history is off or not open.

**Example:**

```lua
clipboard.clear_history("custom", false, "2026-12-01", "2026-12-07")
```

### clipboard.set_remove_after

**Expects:** `"hour"`, `"day"`, `"week"` (the default), `"month"` (30
days) or `"year"`.

**Does:** sets how long an item is kept. **A shorter time deletes the
older items** within about a minute. Favorites stay. Where `init.lua`
sets a time too, that one returns at the next load and deletes what it
does not keep, a longer time you chose meanwhile or not.

**Example:**

```lua
clipboard.set_remove_after("month")
```

### clipboard.set_history_limit

**Expects:** whole megabytes, `0` for no limit. The default is `1000`.

**Does:** sets how large the history may grow. **A smaller limit
deletes the oldest items** within about a minute. Favorites stay, and
once they alone fill the limit no new copy is kept. A limit in
`init.lua` returns at the next load and deletes down to it.

**Example:**

```lua
clipboard.set_history_limit(5000)
```

### clipboard.set_skip_larger_than

**Expects:** whole megabytes, `0` for any size. The default is `50`.

**Does:** leaves a larger copy out of the history. It still pastes as
usual, and nothing already kept is deleted.

**Example:**

```lua
clipboard.set_skip_larger_than(200)
```

### clipboard.set_merge_within

**Expects:** whole seconds, `0` to never merge. The default is `30`.

**Does:** when you copy a text again with a bit more or less of it
within this time, the new copy replaces the newest item instead of
adding one. A favorite is never replaced.

**Example:**

```lua
clipboard.set_merge_within(0)
```

### clipboard.set_skip_apps

**Expects:** apps, as a table or one per argument: bundle ids, or the
process name of an app without one. None clears the list.

**Does:** replaces the list of apps whose copies are never kept.
1Password, Bitwarden, Keychain Access and Passwords are always left
out and are not on the list. To add an app, name the ones
[`clipboard.current`](#clipboardcurrent) lists too.

KiwiDesk goes by the app in front when a copy is made, so it cannot
leave out a copy made in the background or on another device.

**Example:**

```lua
clipboard.set_skip_apps({ "org.keepassxc.keepassxc" })
```

### clipboard.set_record_remote_copies

**Expects:** `true` (the default) or `false`.

**Does:** keeps what you copy on your iPhone, iPad or another Mac, or
leaves it out. A password copied there is left out only where the copy
is marked as one.

**Example:**

```lua
clipboard.set_record_remote_copies(false)
```

### clipboard.use_default_settings

**Expects:** nothing.

**Does:** replaces clipboard settings that can't be read, keeps the
history and turns it on. It writes the last settings KiwiDesk read since
it started. If it read none, it writes the defaults, and **their one
week and 1000 MB may delete older items**. It is refused while the
settings can be read, where there is no history to keep, and where a
newer KiwiDesk wrote them.

### clipboard.retry

**Expects:** nothing.

**Does:** tries again to open a history that did not open, as **Try
Again** does. macOS may ask for your keychain password. It is refused
while the history is off, and does not help where the reason is
`"config"` (fix `init.lua` and reload) or `"reads_denied"` (allow
KiwiDesk to read the clipboard).

### clipboard.current

**Expects:** nothing.

**Does:** returns four fields:

- `state`: `"off"`, `"opening"`, `"recording"`, `"unavailable"` (new
  copies are not kept), `"stopped"` (KiwiDesk manages no windows),
  `"deleting"` or `"delete_owed"` (off, but part of the history could
  not be deleted).
- `reason`: why it is unavailable — `"key"` (the keychain is locked or
  refused), `"files"`, `"settings"` (they can't be read, or a newer
  KiwiDesk wrote them), `"newer_format"` (a newer KiwiDesk wrote the
  history), `"config"` (`init.lua` failed) or `"reads_denied"` (macOS
  does not let KiwiDesk read the clipboard) — or
  `"favorites_fill_limit"` while it records and the favorites leave no
  room. While it records, `"settings"` means that the settings broke
  since and can't be changed. Null otherwise.
- `last_clear`: `"running"`, `"done"` or `"failed"`, null before the
  first clear since KiwiDesk started or the history was deleted.
- `settings`: the values in force under the setters' names,
  `remove_after` to `record_remote_copies`. Null where they were never
  read.

It never says what was copied, how much or when.
:::

## Keybindings

```lua
KiwiDesk.bind("cmd+alt+left", function()
    KiwiDesk.focus("left")
end)
KiwiDesk.bind("cmd+alt+f", function()
    KiwiDesk.make_floating()
end)
```

### Modifiers and Keys

**Modifiers:** `cmd`/`command`, `alt`/`opt`/`option`,
`ctrl`/`control`, `shift`.

`hyper` is KiwiDesk's own Hyper modifier, live once
[`set_hyper_key`](#set_hyper_key) names a key; it combines with
any of the others (`"hyper+cmd+ctrl+x"`). Held, a Hyper combo is
its chord without `hyper`, so an enabled macOS shortcut on that
chord (`hyper+cmd+space` is Spotlight's) still wins.

The input-source shortcuts are the exception. A KiwiDesk row on
**⌃⌥Space**, a Hyper combo held to it included, fires, and macOS
does not switch the input source while it is bound. On **⌃Space**
only a leader, a step key or a sided row does the same: a plain
row or a Hyper combo fires and macOS still switches the input
source, so turn macOS's shortcut off first (System Settings ▸
Keyboard ▸ Keyboard Shortcuts ▸ Input Sources).

**⌘⇥**, **⇧⌘⇥** and **⌘Space** work like any other shortcut: bind
one and the macOS App Switcher or Spotlight stops answering it while
it is bound, and comes back when you clear it, quit KiwiDesk or it
stops managing windows
([#3136](https://github.com/KiwiCanopy/KiwiDesk/issues/3136)):

```lua
KiwiDesk.bind("cmd+tab", function()
  kiwihub.show_last_app()
end)
KiwiDesk.bind("cmd+space", function()
  kiwihub.show("windows")
end)
```

KiwiDesk needs Accessibility for this; without it macOS answers
first, as it does in a password field
([accepted limitations](accepted-limitations.md)).

A side is `l` or `r` before a short name: `lcmd` / `rcmd`,
`lopt` / `ropt`, `lalt` / `ralt`, `lshift` / `rshift`, `lctrl` /
`rctrl` (`"rcmd+h"`). It counts only while
[`set_modifier_sides`](#set_modifier_sides) is on. Two spellings
of one modifier (`"lcmd+rcmd+h"`, `"cmd+rcmd+h"`) and a side with
`hyper` are unrecognized.

**A modifier tapped alone** binds like a chord. The modifier twice
is a double tap: `"cmd+cmd"` taps either ⌘ twice (the same key both
times), `"ropt+ropt"` the right ⌥ twice. One modifier alone is a
single tap: `"rcmd"` taps the right ⌘ once, `"cmd"` either ⌘ once.
Beside a sided tap of the same modifier, an either-side tap keeps
the other key. Three taps or more are unrecognized. A tap counts when
each press is shorter than 250 ms, the second follows within
300 ms, and no key or click comes between. Unlike a sided chord, a
tap keeps its side with `set_modifier_sides` off. A single tap on a
key that also has a double tap waits 300 ms before it fires. A tap
needs Accessibility; if macOS refuses it, a tap does not fire and
its row is flagged.

**Keys:** letters, digits, `left`, `right`, `up`, `down`,
`home`, `end`, `pageup`, `pagedown`, `space`,
`return`/`enter`, `tab`, `escape`/`esc`, `f1`–`f12`, and
punctuation.

**Punctuation aliases:** both the symbol and the word form work, so
`";"` and `"semicolon"` are the same key. Aliases:
- `comma`/`,`
- `period`/`.`
- `slash`/`/`
- `backslash`/`\`
- `minus`/`-`
- `equal`/`=`
- `leftbracket`/`[`
- `rightbracket`/`]`
- `grave`/`backtick`/`` ` ``
- `quote`/`apostrophe`/`'`
- `return`/`enter`
- `delete`/`backspace`
- `escape`/`esc`

**The numeric keypad.** Its ten digits are the **same key** as
their number-row twin — a binding written `control+option+4`
fires from either, and the two cannot be bound apart. Every
other keypad key is its own key: `keypadplus`, `keypadminus`,
`keypadmultiply`, `keypaddivide`, `keypaddecimal`,
`keypadequals`, `keypadenter`, `keypadclear`.
`keypad0`–`keypad9` are accepted as spellings of the plain
digits and resolve to them, so the recorder writes `4` whichever
of the two keys you press.

Keypad digits work whenever the keypad sends digits. Apple
keypads always do (a Clear key sits where PC keyboards put Num
Lock); a third-party PC keyboard with Num Lock **off** sends
navigation keys from the keypad instead, and no keypad shortcut
fires.

The Settings app's shortcut recorder writes the long forms
(`command`, `option`, `semicolon`, …), save for a modifier tap,
which it writes short (`cmd+cmd`, `rcmd`); every alias round-trips.

A combo is any set of modifiers plus **exactly one key**, or a
modifier tap (above).
Multi-key chords (`cmd+j+k`) are not expressible; a hand-written
combo that doesn't parse is never registered, and the Shortcuts
page flags the row with ⚠ *"isn't a recognized shortcut"*.

### Shortcut Layers

Define vim-style layers; only the active layer's bindings
fire:

```lua
KiwiDesk.define_layer("resize", {
    ["h"]      = function() KiwiDesk.resize("x", -50) end,
    ["l"]      = function() KiwiDesk.resize("x", 50) end,
    ["j"]      = function() KiwiDesk.resize("y", -50) end,
    ["k"]      = function() KiwiDesk.resize("y", 50) end,
    ["escape"] = function() KiwiDesk.switch_layer("default") end,
})

KiwiDesk.bind("ctrl+alt+r", function()
    KiwiDesk.switch_layer("resize")
end)
```

#### switch_layer

**Expects:** a layer name: one `define_layer` declared, or
`"default"`.

**Does:** makes that layer the active one, so only its bindings
fire until the next switch. An unknown name changes nothing and
is logged.

An unknown name returns `nil` plus the message.

:::unreleased
The CLI and an AI app can call it too: `kiwidesk switch_layer resize`.
:::

#### resize

**Expects:**

- An axis: `"x"` or `"y"`.
- A delta (points; positive = grow, negative = shrink).

**Does:** grows or shrinks the focused window. A **floating**
focused window resizes itself directly, in every layout mode:
`"x"` changes its width by the delta, `"y"` its height, floored
at its **effective minimum** — `min_window_size`, raised by a
larger minimum the app itself enforces once KiwiDesk has learned
it (#677). A window already smaller than that shrinks no
further.

On a floating window whose app holds its aspect ratio, such as mpv
or QuickTime Player, either axis scales both, and both stop at the
first floor or screen edge. KiwiDesk learns this from the first
press on that window; a first grow lands about a second late (#2973).

"Floating" here is the window's *effective* float (#1184): its
own float flag — set by a toggle, `make_floating`, a
`float_rules` entry or KiwiDesk's own detection — **or**
membership of a space set to the floating layout.

A floating window's `min_window_size` is Floating's
([`set_min_window_size`](#set_min_window_size)), whatever layout
its space uses: its width for `"x"`, its height for `"y"`.

The delta is split between **both** edges (#1091), so a float
grows and shrinks around its own centre. An edge already against
the boundary is *pinned* and the whole delta goes to the other
side. When both edges are against it, a grow refuses and
flashes a pill. Shrinking pins the same way.

The boundary is the screen's visible bounds, less a bar on the top
edge and the focus ring's reach: a float grows under a bottom or side
bar to the screen's edge, as a drag can take it (#3163).

A window whose app refuses the size stays where it is and `resize`
still reports success; one that takes part of the size moves only as
far as the size did. An app that keeps an axis or its ratio can show
the half step for a moment at a screen's right or bottom edge, or
off every screen
([#2981](https://github.com/KiwiCanopy/KiwiDesk/issues/2981)).

Tiled windows resize in bsp, stack, scrolling, track and grid
layouts; monocle reports "not supported" and flashes a pill on
the focused window saying the layout has no resizing (#1255). In
a grid, `"x"` moves the edge the focused cell shares with the
column after it — or, for the last column, the one before — and
`"y"` does the same for rows, so the neighbour gives exactly what
the focused column takes and no other column moves (#763). A
mouse drag on a cell's inner edge moves that edge the same way.
The sizes are kept as [column and row weights](#gridset_column_weight)
in a session layer that
[`reset_layout_sizing`](#reset_layout_sizing) clears.

`set_refusal_sound(true)` adds the system alert sound
to that pill; only a hotkey fire sounds, so CLI and IPC callers
see the pill and read the error JSON without hearing anything.

A focused window in **native full screen** — floating or tiled,
whatever the space's layout — is refused ahead of both routes
(#1298): the press writes nothing, moves no other window, and
flashes a pill on the full-screen window saying full-screen
windows can't be resized; CLI and IPC callers read `the focused
window is fullscreen`.

A resize a size limit **truncates** (#933) — a shrink reaching
the focused window's effective minimum, a grow stopped where a
neighbor would drop below its own, or a grow reaching the
focused window's learned app maximum (scrolling, #1055; cued on
the resized window alone) — still applies the part that fits and
cues the refusal on the first truncated attempt. On a scrolling
space, a press the focused window's own learned bound blocks
outright (grow at its maximum, shrink at its minimum) refuses in
place: nothing applied, no neighbor moved, same bounce and pill
(#1057). The focus ring gives the rubber-band bounce of a
dead-end focus move (#436), and a pill names the reason on the
window that cannot shrink; on a refused grow the resized window
also names the reason while the blocking neighbor marks itself
at its minimum. Keyboard and mouse resizes share these clamps
and cues.

Along a run's scroll direction — a Stack zone, a Track track, an
auto-sized Grid's last track once the grid is full, a BSP chain —
a grow does not stop at a neighbour's minimum (#2709): the
neighbour it squeezes waits in the run, the grown window takes its
room, and the overflow mark's `+n` counts it. A mouse drag pushes
the neighbour on the side of the edge it moved; the keyboard
squeezes both sides and sends the last window in order. A window
alone in its run always fills it: any shrink gives up what the
next window needs at its minimum and that window comes back, the
one past the moved edge first (for the keyboard, the one after the
run), then the other end's once that side has none waiting. A next
window that cannot fit refuses the shrink. Beside a shown window a shrink widens that window, and a
waiting window comes back when you focus it or when every window
fits. The window keeps its length, like the stack and
track weights, while windows wait in its run, until it ends as any
size set by hand does (*What ends them* below) or the window moves
between a Stack's zones. Across the
run, in a Grid's last track while it draws its cells and in BSP's
halved splits a grow still stops at the neighbour's minimum.

:::unreleased
A shared Scrolling column is a run too. An app's own minimum is its floor
there, and no cell plate is shown.
:::

The pill says *whose* minimum it was (#1261): "Minimum window
size reached" and "Neighboring window at its minimum size" mean
the `min_window_size` bound, and lowering it helps; "This app
won't go smaller" and "Neighboring app won't go smaller" mean
the app's own learned floor, which no setting moves.

In BSP, Stack, Track and Grid a press stops at `min_window_size`
alone, so only the first pair is said there: an app's own minimum
shows a [cell plate](#when-windows-no-longer-fit) rather than
stopping a press.

The neighbour pair names the neighbour's app: "Neighboring
Safari window is at the minimum window size" is the
`min_window_size` bound, "Neighboring Safari window won't go
smaller" the app's own floor. Where the app's name is unknown the
nameless sentences above stay.

In **bsp**, the window that cannot shrink is often not the one
you are resizing (#1259). A window holding the whole height —
the first window, when the layout splits side by side — cannot
change height; that press moves the split *between its
neighbours*, and when one of them reaches its minimum the pill
goes on that neighbour while the focused window reads
"Neighboring window at its minimum size". Where the arrangement
has no split on that axis — two windows side by side, asked for
height — the press says so on the first try ("This zone divides
widths, not heights"); the stored ratio still records what a
later split on that axis will open at. Where the group an axis
divides holds only ONE member, the press says so instead
(#1258): "Nothing to divide here — try the other axis" where
the other axis does divide, and "This zone has nothing to
divide" where neither does. That covers a stack window alone in
its column, a stack space with an empty stack zone, a space
whose windows share one track, a window that fills its own
track, and a bsp space of one. In the stack and track cases the
press returns an error and CLI and IPC callers get the longer,
layout-specific text; the two ratio cases report success, since
the ratio is stored either way.

**Held, the chord glides (#1056, #1082).** A hotkey whose press
ran exactly one command, a successful `resize`, keeps applying
while you hold it: one step on the press, then, after your Mac's
own key-repeat delay, a continuous **glide** on the screen's
frame clock. Each frame moves a fraction of *that binding's own
delta*, at a speed in steps per second that starts gently and
ramps up over a second or two. The amount moved is the frame's
elapsed time × that speed, so the same hold travels the same
distance on a 60 Hz screen, a 120 Hz one, and a ProMotion panel
changing rate mid-hold.

The glide re-issues the **command your press ran**,
with a scaled delta — never the binding's Lua body, which runs
exactly once, on the press. Whether a binding glides is decided
by what its press **did**: a body that runs two commands, or a
verb that does not glide, fires once per press, and `focus`/`swap`
never glide. A body that rebuilds its own bindings (`bind` inside the
body) arms nothing.

While [`set_modifier_sides`](#set_modifier_sides) is on, a
shortcut whose keys a sided shortcut also uses — sided or not —
fires once per press.

A shortcut KiwiDesk takes from macOS — **⌘⇥**, **⇧⌘⇥** or
**⌘Space** — fires once per press too. KiwiHub's own back key steps
on while held, **⇧⌘⇥** included.

A limit (#933/#1055) ends the run; scrolling's wordless out-of-screen
stop keeps gliding harmlessly until release.

[`move_floating`](#move_floating) glides the same way.

A hold reaching a limit stops with no pill, and a fresh press there
shows it (#3017).

Releasing the chord, switching layers, or arming a Settings
shortcut recorder ends the run immediately.

A glide writes each frame instantly, on every layout and on a
floating window alike, whatever `animations.set_on_window_resize`
says and under system **Reduce Motion** (#1082/#1090).

A glide along a run stops with the neighbour at its minimum and pushes
nothing; pressing again pushes one window
([#2709](https://github.com/KiwiCanopy/KiwiDesk/issues/2709)).

A floating resize accumulates against what was last
*commanded* — the in-flight animation's target where one exists
(#129), and the glide's own record where none does — rather than
the lagging AX echo. That record is readable only by a glide
frame and is retired at the start of the next press. A fast run
of separate **presses** still re-reads the echo between them and
can come up short; see
[accepted limitations](accepted-limitations.md).

What the `delta` adjusts depends on the layout:

- **bsp** — per-axis (#56): `"x"` nudges the side-by-side split
  ratio (`bsp.set_ratio_h`), `"y"` the stacked one
  (`bsp.set_ratio_v`). Focus-aware in direction (#122): a
  positive delta grows the *focused* window's region, so with a
  right/bottom window focused it lowers the shared ratio — the
  same side rule a mouse drag of that window's edge uses. All
  same-orientation splits share the one ratio; with no focused
  window the delta moves the left/top region. The write stops
  at the bound that keeps both regions at their effective
  minimums (per side, #933) within the area the layout fills
  (#383) — the screen minus any Space Bar strip.

  Each split keeps its own ratio (#3672): a press moves the
  focused window's own split where it runs along the axis, else
  the nearest split above it on the axis, so a positive delta
  grows the focused window by `delta` points and leaves every
  other split where it is. A mouse drag moves the split behind
  the edge it moved. A window no split bounds on the axis refuses
  the press.
- **stack** — focus-aware (#67). `"x"` moves the master/stack
  split *in the direction that grows the focused window*: with
  a master focused, a positive delta raises the master ratio;
  with a stack window focused, it lowers the ratio. The write
  stops at the bound that keeps both zones at their effective
  minimums (per zone, #933) within the area the layout fills
  (#44). `"y"` grows or shrinks the focused window's vertical
  share of its column via per-window weights — session-scoped and
  never saved to a profile; *What ends them* below says how long
  one lasts. If the focused window is alone in its column, `"y"`
  reports an error.

- **scrolling** — adjusts the slot size in real points along
  the layout's own scroll axis (columns for horizontal, rows for
  vertical), whichever `axis` you pass — the `x`/`y` argument
  does not steer it.

  :::unreleased
  For a window that shares its column, `"y"` resizes it within the
  column instead (`"x"` where the space scrolls up and down).
  :::
- **track** — every resize has one target (#128). The axis
  **across** the tracks (`"x"` for columns, `"y"` for rows)
  grows or shrinks the focused window's whole *track*; the axis
  **along** them grows the focused window's *share within its
  track* — the same per-window weights as the stack's `"y"`
  path, with the same session-scoped lifetime and
  effective-minimum cap (#933). A single track cannot trade
  cross-axis area, and a window alone in its track has no share
  to grow; both report an error. In the track layout — and only
  there — session weights are also **healed** whenever the
  arrangement changes around them (#944): once another track
  opens or a member joins a track, the next layout pass shaves
  the largest weights just enough that every track and share
  can still hold `min_window_size`. Weights that still fit are
  never touched. A stack column's per-window weights keep only
  the write-time clamp (see the accepted limitations).

The area a layout fills, which every bound above is taken
within, is the screen minus the [KiwiShelf](#kiwishelf) strip
wherever a bar draws in that layout (#1517).

**Where the ratio write lands (#458):** in a **session layer
scoped to that space** — never the shared global, so resizing
one space does not visibly resize every other space, and never
a per-space override, authored or not, so what
`bsp.set_ratio_h_override` or the Settings override editor set
stays the number you wrote and
[`reset_layout_sizing`](#reset_layout_sizing) can return to it.
Session values behave like the stack's per-window weights:
never saved to a profile, gone when KiwiDesk quits, reseeded from config
on a real mode change, `reload_config`, `load_profile` (or any
other explicit profile/preset/GUI apply), and dropped
for a
field the moment you set it explicitly — its global
(`bsp.set_ratio_h`, `stack.set_master_ratio`,
`scroll.set_slot_size`) drops it on every space, its `_override`
twin on that space — so an explicit write always shows. This
covers the BSP split ratios, the stack master ratio, and the
scrolling slot size — the three interactive-resize knobs —
consistently.

The session layer is kept per macOS Desktop and per profile live
on it: a Space shown on two Desktops keeps its own sizes on each,
switching profile keeps each profile's sizes for when it returns,
and a Desktop where you have not resized it under the live profile
uses the override, then the global. A screen connected since the
last Desktop switch, or a Mac where KiwiDesk cannot read which
Desktop is shown, shares one set of sizes across those Desktops
([accepted limitations](accepted-limitations.md)). An in-place
restart keeps every Desktop's sizes.

What ends them:

| What happens | Sizes that end |
|---|---|
| A Desktop switch or a profile switch | none |
| `load_profile` | those on the Desktops shown now |
| Saving a stored profile in Settings | that profile's, on every Desktop |
| `reload_config`, or saving Live in Settings | all |
| An `_override` setter, or `set_mode` | that Space's, on every Desktop |
| A global setter such as `bsp.set_ratio_h` | that field's, everywhere |
| `reset_layout_sizing` | this Space's here; with `all`, every one |

:::unreleased
A size also ends once it no longer divides windows. When a window
closes, or you move it to another Space, or to another Desktop with
[`move_to_desktop`](#move_to_desktop), KiwiDesk drops each size that
has windows on one side only, and the configured value applies again.
`stack.set_master_count` and its override do the same where the new
count leaves a side empty, and so does a Settings save or loading the
live profile again when it changes the master count.

| Layout | The size ends when |
|---|---|
| BSP | one side of the split is empty |
| Stack | the master or the stack area is empty; a window's weight ends when it is alone in its area |
| Track | one track is left; a window's weight ends when it is alone in its track |
| Grid | one window is left |
| Scrolling | one window is left; a window's share ends when it is alone in its column |

When that leaves one window in a Space, every size `resize` set there
is gone. A window that is minimized, hidden, floated by hand, in the
pocket or in full screen still counts as there, and has its own size
when it returns, unless that size ended meanwhile. A length that keeps
another window waiting out of view ends when a window is minimized or
hidden and all the others then fit: the waiting window shows again, and
the return does not push it back out. A minimized window
restored in another Space stops counting in the one it left. Switching
Desktops, or moving a window in Mission Control, ends nothing by
itself. An app that quits closes its windows.
:::

**Example:**

```lua
KiwiDesk.resize("x", -50)
KiwiDesk.resize("y", 50)
```

A layer switch is also an event: `KiwiDesk.on("layer_change",
function(from, to) … end)` hears every change of the active
layer — `switch_layer`, or a profile switch returning you to
`default` — and nothing for a switch to the layer already
active ([Events](#events)). A config reload returns you to
`default` too, but it also replaces every Lua callback, so only
the CLI event stream hears that one.

#### Layer Icons

An optional third argument to `define_layer` sets the layer's
icon — an SF Symbol name or a flat emoji. While the layer is
active, the KiwiDesk status item swaps to it, and the Space Bar
shows it as one item ahead of the Spaces; a layer without an
icon shows the first two characters of its name there,
uppercased. The default layer (`KiwiDesk.bind`) never takes an
icon — the status item shows the standard KiwiDesk glyph.

The icon also leads the layer's chip in Settings ▸ Shortcuts ▸
Layers and its Switch to row there and on KiwiHub's Shortcuts
side; a layer without one keeps the plain chip and the generic
layers symbol on its row.

Where the status item lists Spaces, the layer's icon — or the
two-character cut of its name — leads them, the way it leads the
bar.

Which Spaces it lists is
[`kiwishelf.set_menu_bar_icon`](#kiwishelfset_menu_bar_icon)'s;
under its default, `"auto"`, it lists the Space a screen is showing
wherever that screen's Space Bar draws nothing at rest
([`space_bar.set_visibility`](#space_barset_visibility)).

**Example:**

```lua
KiwiDesk.define_layer("resize", { --[[ bindings ]] },
    { icon = "arrow.left.and.right" })
KiwiDesk.define_layer("service", { --[[ bindings ]] },
    { icon = "⚙️" })
```

#### Describing a Shortcut

**Expects:** an optional third table on `KiwiDesk.bind`, or a
`{ fn = …, … }` table in place of a function in a `define_layer`
table, with any of:

- `desc` — what the shortcut does, in your words.
- `group` — the shortcut group it is listed in: a built-in
  group's token (`focus`, `move_windows`, `layout`, `size_float`,
  `kiwivision`, `kiwishelf`, `apps`) puts it there, whatever its
  case and the spaces around it; any other name makes a shortcut
  group of its own.
- `symbol` — an SF Symbol name for its row.

**Does:** KiwiHub's Shortcuts side lists the shortcut under its
description instead of its Lua, in its group, wearing its symbol.
A group of your own is listed after the built-in ones and before
Personal, under the name as written. Without a symbol a row wears
`</>`; a name that is not an SF Symbol shows `</>` too and is
listed in Config Issues, and the shortcut still works.

A shortcut whose action KiwiHub knows — `KiwiDesk.focus("left")` —
keeps its built-in name, group and symbol for each field it leaves
empty, and shows the ones it sets. An inactive or unavailable
shortcut stays in its own section whatever its group.
[`shortcut.list_groups`](#shortcutlist_groups) lists the names in
use.

A row in Settings ▸ Shortcuts ▸ Personal ▸ Lua bindings sets the
same three fields for a shortcut Settings made. A shortcut
`init.lua` binds is not listed there.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+shift+f", move_and_follow, {
  desc = "Move to the next Space and follow",
  group = "Move and follow",
  symbol = "arrow.right.square",
})
KiwiDesk.define_layer("resize", {
  ["h"] = { fn = shrink, desc = "Narrower", group = "size_float" },
})
```

### Key Sequences

#### define_sequence

**Expects:**

- A leader: a combo (`"ctrl+alt+space"`) or a
  [modifier tap](#modifiers-and-keys) (`"cmd+cmd"`), never a Hyper
  chord.
- A table of step keys. Each value is a function, a
  `{ fn = …, name = …, desc = …, group = …, symbol = … }` table, or
  `{ name = "…", keys = { … } }`, a key that opens a further step,
  which may take a `symbol` for the panel (`folder` when absent).
  A step key is a combo; a modifier tap, a Hyper chord and a plain
  `escape` or `delete` are skipped and logged.
- Optionally, a table with `name`, the leader's name, `layer`, the
  layer it belongs to (`"default"` when absent), and `desc`,
  `group` and `symbol`.

**Does:** pressing the leader opens step 1; each key then runs its
function or opens its next step. After 0.25 s a panel lists the
step's keys under the leader's name, the steps taken above them,
end keys under their `name` or `desc` in their shortcut group.
`escape` or the leader again cancels; `delete` goes back one step,
and at step 1 cancels; a click or a Space or Desktop switch
cancels. The panel opens where KiwiHub opens; past KiwiHub's
height its end keys scroll, with **↑** **↓** **Page Up** **Page
Down**, the scroll wheel, or a [`kiwihub.set_key`](#kiwihubset_key)
combo for one of those keys. A key the step does not hold leaves
the step open and plays the refusal sound while
[`set_refusal_sound`](#set_refusal_sound) is on, off by default
([#1871](https://github.com/KiwiCanopy/KiwiDesk/issues/1871)).
macOS's own shortcuts still work while a sequence is open: a
screenshot, Zoom, Invert colours, contrast and Dock hiding leave the
panel up; Spotlight, Finder search, the macOS App Switcher, Force Quit,
Mission Control, Desktop switching and the next input source close
the sequence first. **⌘Q**, **⌘W**, **⌘M** and **⌘H** stay with the
sequence. A step key wins its chord over a screenshot, Dock hiding,
Spotlight, Finder search, the macOS App Switcher, Mission Control and the
next input source, and an arrow or page key recorded as a step key
runs it rather than scrolling; Settings flags a step key on Zoom,
Invert colours, contrast, Desktop switching or Force Quit as not
working.

A screenshot's own click leaves the sequence open: after **⌘⇧4** or
**⌃⌘⇧4**, the one click or drag that takes the shot does not cancel
it, and after **⌘⇧5** the toolbar's clicks do not, until the next key
press. **Space**, **Return** and **Escape** reach the screenshot in
the meantime and are no such key press: **Escape** cancels the
screenshot and leaves the sequence open. Past 60 seconds a click
cancels again
([#3412](https://github.com/KiwiCanopy/KiwiDesk/issues/3412)).

The previous input source (**⌃Space** by default) is treated like
the next one: it closes an open sequence, and a step key or a
leader on its chord wins it.

A step key matches its chord exactly, modifiers included: with
the leader's modifiers still held, `w` does not fire, and
`ctrl+alt+w` is a different key. The leader wins its chord: a
`KiwiDesk.bind` on the same chord in its layer is not registered
and is flagged. A second `define_sequence` on one leader replaces
the first. A leader on a macOS shortcut takes that chord from macOS
while the sequence is bound: on `ctrl+alt+space`, as in the example
below, the input source does not switch, and on **⌘Space** Spotlight
does not open. Settings flags a leader on the shortcuts a step key
cannot win as not working, the same way.
A leader works only through KiwiDesk's keyboard tap; if
macOS refuses the tap (Accessibility not granted), it does nothing
and is flagged. The CLI and an AI app build a sequence one key at a
time with [`shortcut.set_sequence_key`](#shortcutset_sequence_key);
`shortcut.remove_sequence` removes one. In Settings, Shortcuts ▸
Personal ▸ Key sequences records one.
Under Secure Input see
[Accepted Limitations](accepted-limitations.md).

**Example:**

```lua
KiwiDesk.define_sequence("ctrl+alt+space", {
  w = { name = "Windows", keys = {
    h = function() KiwiDesk.focus("left") end,
    l = function() KiwiDesk.focus("right") end,
  } },
  t = { fn = function() KiwiDesk.toggle_float() end,
        desc = "Float or tile" },
}, { name = "Leader" })
```

### Config Cascade (Per-Profile Keybindings)

Keybindings resolve through a two-level cascade, like tiling
(global settings ← profile):

> **The base config is the seed; the profile wins.** The base
> shortcuts (the app's `gui.json`, or your Lua-declared binds
> in a hand-written config) apply first. When the loaded
> profile carries a `"layers"` override, each of its rows
> shadows the base row with the same combo in the same layer;
> everything the profile does not mention stays active.
> Event hooks fire on their event — they are never a cascade
> layer.

The override is **sparse and soft**:

- A profile stores only the layers and rows that diverge; a
  profile without a `"layers"` key inherits the base shortcuts
  completely.
- Rebinding the same combo differently per profile stays
  possible. A base layer's icon a profile clears reverts to the
  base icon.
- Keybindings live in ONE home: the structured config (gui.json +
  profiles) when GUI-managed, or your `init.lua` otherwise —
  never merged. Hand-written binds that evade the managed-
  vocabulary detection are silently unregistered on every reload
  while GUI-managed.

A profile can also leave a base binding out: its layer entry
lists the combo under `"removed"`, and that base row is not
registered while the profile is loaded. That includes your
profile-switch shortcut — leave it in, or switch from the menu
bar.

Profiles re-resolve their bindings whenever they apply: on
`load_profile`, on a screen change, and on a Desktop binding
switch. Switching profiles also returns you to the default
layer.

### Shortcut verbs

The `shortcut` table reads and writes the saved shortcuts of the
live profile from Lua, the CLI and an AI app. Shortcuts
load only from the saved files, so a write saves at once and the
key works straight away — the shortcut rows alone, never the rest
of the profile. A new shortcut goes into the shared base on the
loaded profile, as Settings ▸ Shortcuts starts one. With
`init.lua` [owning the config](#what-coexists-with-the-settings-app-and-what-doesnt),
or no saved profile live, the verbs
refuse, save `shortcut.list_groups`, which reads the shortcuts in
effect.

They edit the default layer.

:::unreleased
A layer's name as the last argument edits that layer instead. The
layer must exist in the live profile; `layer.add` in the
[CLI](cli.md) makes one. `shortcut.set` and
`shortcut.set_sequence_key` read it only after the command's
arguments given as a list, `{}` for none. While Settings holds unsaved
changes, naming another layer than the default one is refused.

```lua
shortcut.set("h", "resize", { "x", -50 }, "resize")
shortcut.remove("h", "resize")
```
:::

#### shortcut.list

**Expects:** nothing.

**Does:** returns the live `profile` and its `layers`, each with
its `name`, whether it is the `default`, and its `shortcuts` —
each `chord` and the `lua` it runs.

A shortcut that describes itself carries its `desc`, `group` and
`symbol` too ([Describing a Shortcut](#describing-a-shortcut)). It
reads the saved files, where
[`shortcut.list_groups`](#shortcutlist_groups) reads the shortcuts
in effect.

:::unreleased
Each shortcut carries the `id` that
[`set_reach`](cli.md#commands) takes.
:::

A [key sequence](#define_sequence) is listed by its leader's
`chord`, with an empty `lua`, its `label` and its `steps`: each
step key an entry of its own, a key that opens more keys carrying
its `label` and `steps` again.

#### shortcut.set

**Expects:** a chord (`"ctrl+alt+h"`), a command's name, and that
command's arguments.

**Does:** binds the chord to one call of the command, built from
the arguments — strings, numbers and booleans. Only a command the
CLI could run is bound: never a destructive one, never `exec` or
another Lua-only verb, so the binding cannot run other Lua. A
chord another action holds, or a command already bound to another
chord, is refused; remove the old binding first. A chord that only
another profile binds counts too: load that profile to remove it.

:::unreleased
That includes a key another profile adds beside a shared shortcut's own.
:::

#### shortcut.remove

**Expects:** a chord.

**Does:** unbinds it, from every profile holding it when it is a
shared shortcut. A chord with no shortcut is refused.

:::unreleased
Only that chord goes: an action's other chords stay. A chord the live
profile adds beside a shared shortcut's own is unbound from the live
profile alone, even where another profile adds the same one.
:::

A chord that opens a key sequence is refused: remove it with
`shortcut.remove_sequence`.

**Example:**

```lua
shortcut.set("ctrl+alt+h", "focus", "left")
shortcut.remove("ctrl+alt+h")
```

#### shortcut.remove_sequence

**Expects:** the chord that opens a key sequence.

**Does:** removes that sequence from its layer, with every
key under it, from every profile holding it when it is shared, and
saves at once. A chord that opens no sequence is refused.

**Example:**

```lua
shortcut.remove_sequence("ctrl+alt+space")
```

#### shortcut.set_sequence_key

**Expects:** the leader chord, a path — the step keys after the
leader, as `"w,h"` or a list — a command's name, and that command's
arguments.

**Does:** binds the last key of the path to one call of the
command, built as [`shortcut.set`](#shortcutset) builds it, so it
never runs other Lua. A leader no sequence holds starts a sequence,
and a missing key on the way becomes a key that opens more keys. It
replaces nothing: a key already bound at that step, a path through
a key that runs a command, a leader chord another shortcut holds, a
Hyper leader and a step key the sequence cannot match are refused,
each with the reason.

#### shortcut.name_sequence_key

**Expects:** the leader chord, a path (empty for the leader
itself), a name, and optionally an SF Symbol name.

**Does:** names the leader or the key that opens more keys, and
sets its icon when a symbol is given; an empty symbol clears it,
and a key with no icon shows `folder`. A key that runs a command is refused, and so is a symbol
that is no SF Symbol.

#### shortcut.remove_sequence_key

**Expects:** the leader chord and a path.

**Does:** removes the key at the end of the path, with every key
under it. An empty path is refused: `shortcut.remove_sequence`
removes a whole sequence.

**Example:**

```lua
shortcut.set_sequence_key("ctrl+alt+space", "w,h", "focus", "left")
shortcut.name_sequence_key("ctrl+alt+space", "w", "Windows", "macwindow")
shortcut.remove_sequence_key("ctrl+alt+space", "w,h")
```

:::unreleased
#### shortcut.restore_defaults

**Expects:** optionally `"profile"` (default) or `"every_profile"`.

**Does:** puts the default layer's shortcuts back to the ones a new
setup starts with and saves at once, on the live profile alone or on
every one. A shortcut of your own stays unless a default takes its
chord. The answer counts the `restored` shortcuts, lists the
`removed` ones and names in `changed_elsewhere` the other profiles
that had changed a default. With `"every_profile"`,
`removed_elsewhere` lists the shortcuts other profiles lost, and
`not_restored` the defaults one of them did not get because a key
sequence of its own has the keys. While Settings holds unsaved changes
it is refused.
:::

#### shortcut.list_groups

**Expects:** nothing.

**Does:** returns `built_in`, the tokens of KiwiHub's built-in
groups, and `custom`, every shortcut group the installed shortcuts
make of their own, each once. It reads the
shortcuts in effect, so it answers with `init.lua` owning the
config too.

## Events

Subscribe to state changes (see also the [recipes](recipes/index.md)):

```lua
KiwiDesk.on("space_change", function(space_id, mode)
    KiwiDesk.exec(
        "sketchybar --trigger space_change SPACE="
        .. space_id)
end)
```

| Event | Lua arguments |
|---|---|
| `space_change` | `space_id`, `mode` |
| `layout_change` | `space_id`, `mode` |
| `focus_change` | `window_id`, `app`, `bundle_id` |
| `monitor_change` | `monitor_count` |
| `desktop_change` | `desktop` (Desktop number now current on the screen that switched, counted across every screen), `screen` (the number of the screen that switched; see below) |
| `window_created` | `window_id`, `app`, `space`, `reason`, `bundle_id` |
| `window_destroyed` | `window_id`, `app`, `space`, `reason`, `bundle_id`, `desktop` (the Desktop number holding a `vanished` window, counted across every screen, else `nil`) |
| `window_moved_to_space` | `window_id`, `app`, `from`, `to`, `bundle_id` |
| `layer_change` | `from`, `to` (layer names, `default` included; fires only when the layer actually changed) |

:::unreleased
A Space bar redraws on `space_change`, `focus_change`,
`monitor_change`, `desktop_change`, `window_created`,
`window_destroyed` and `window_moved_to_space`; `lineup_change` is
for a client that shows the lineup. Splitting a screen with
[`set_display_areas`](#set_display_areas), making it whole again,
or a reload of `init.lua` that rearranges the Spaces on screen — a
Space's area, the shown Spaces or their order — fires one
`space_change`; the same split again fires none.
:::

Switching to what is already shown, by a Space or lineup verb that
focuses, a gesture or a click on the Space Bar, fires no
`space_change`: the focused Space and every Space on screen stay as
they were.

`layout_change` fires once for each Space whose layout changed,
whichever way it changed: a layout verb, a profile load, a
`reload_config` or a Save in Settings. The Space need not be the
focused one. Setting the layout a Space already has fires none, and
so does a reload that leaves the layouts as they were.

`lineup_change` fires when the
[lineup shown now](#focus_lineup--focus_lineup_next--focus_lineup_previous--focus_lineup_last)
changes, to none included. Its Lua arguments are `name` (`nil`
where none is shown), `cells` (each cell's slot key to its Space,
empty where none is) and `space_id`, the focused Space (`""`
where none is). A Space or lineup verb's switch fires it after its
own `space_change`, or alone where that switch fires none; any
other change of the Spaces shown, such as a
[`move_space_to_display`](#move_space_to_display) or a switch macOS
makes, may fire it first. A
`focus_spaces` call that leaves the lineup shown now as it was
fires none, so a `space_change` callback that wants every Space
on screen reads [get_state](#get_state)'s per-Space `shown`.

:::unreleased
`lineup_change` also fires when the lineup shown now keeps its name
but its `cells` change, such as when it is defined again with other
cells; the same cells again fire none.
:::

`look_change` fires when the look on screen changes, whichever way
it changed. Its Lua arguments are `name`, `worn`, `colors` and
`style`, as [`look.current`](#lookcurrent) returns them; `name` and
`worn` are `nil` where no look matches. `colors` and `style` are
tables keyed by path:

```lua
KiwiDesk.on("look_change", function(name, worn, colors, style)
    local fill = colors["kiwishelf.fill_color"]
end)
```

It fires about a quarter of a second after the last change, so a
script that sets a theme color by color sends one event, and a
change undone within that time sends none. It fires once at launch,
when KiwiDesk has finished starting. A
`reload_config` that leaves the look as it was sends none, and so do
saving, renaming or deleting a look and changing only its wallpaper,
so `name` is the look's name when its colors or style last changed.

A color is the stored value, before glass and dimming. An empty one
is Automatic: KiwiDesk picks it. `style` includes the look's
animation settings, so compare `colors` where only those matter.
A listener that answers the event by setting other KiwiDesk colors
fires it again, and can do so without end.

`desktop_change`'s `screen` is the switched screen's
[Screen N](#move_space_to_display), and `main` says whether it is the
main screen; the Lua callback receives the number second and `main`
third. Test `main`, not the number, for the main screen.

The window lifecycle events fire even when focus does not change
(a background window opening or closing). `space` is always the
space the window lives in — for `window_destroyed`, the one it
disappeared from, even when that space is not active. In the
CLI event stream the key is `space_id` (matching `space_change`)
and an unknown space is JSON `null`; the Lua callback receives
`""` instead.

Every window event also carries the owning app's `bundle_id` —
the identity key that app rules (`float_rules`, `app_rules`) and
`focus_or_spawn` match on; the display `app` name is
locale-dependent. It is the trailing Lua argument (skip it if
you don't need it), `""` for unbundled processes; in the CLI
event stream the key is `bundle_id`, JSON `null` when unknown.

When the number of screens changes, `monitor_change` fires once
the screens have stopped changing for a second (at most five
seconds after the first change), with the count they settled on. macOS briefly reports an in-between layout on
some changes, such as disconnecting an Apple Vision Pro, and the
profile is chosen only for the settled one.

`window_moved_to_space` fires when a window moves to another
Space through `move_to_space` (with or without follow), a drop
on the Space Bar, a drag onto another screen, gather, a KiwiHub
Move here, or a Desktop move onto a Desktop already on screen.
Profile loads, session restores and a late app rule's filing
stay silent. JSON keys: `from_space_id` (null
if unknown) and `to_space_id`.

The lifecycle events track the *visible window set*, not app
lifecycle: deminiaturizing surfaces as `window_created`, and
switching macOS Desktops makes every managed window on the old
Desktop vanish from the accessibility tree and reappear on
return. The `reason` argument says which kind of change fired:

- `window_created` — `"new"` (a genuinely new window),
  `"returned"` (back from another macOS Desktop, from an app that
  was unhidden, or from a session restore), `"restored"`
  (deminiaturized).
- `window_destroyed` — `"closed"` (a real close), `"minimized"`
  (it will come back as `"restored"`), `"hidden"` (its app was
  hidden, with cmd+H or by hiding itself as its last window
  closed; the window is untouched and comes back as
  `"returned"`), `"vanished"` (the window is on a macOS Desktop
  no screen is showing; it comes back as `"returned"`, and the
  sixth argument, `desktop`, names the Desktop holding it where
  the Desktop can be read — `nil` on a Mac without SkyLight).

:::unreleased
Quit an app and each of its windows that had already left as
`"hidden"`, `"vanished"` or `"minimized"` fires once more, with
reason `"closed"`. A window that was on another Desktop when
KiwiDesk started, or hidden since before KiwiDesk restarted, fires
it too, with no earlier event. `space` is the space the window left,
or `""` for one in no space, such as a minimized or pocketed window.
:::

`window_created` also reports `"existing"`: a window that was
already open when KiwiDesk began managing it — every window found
when KiwiDesk starts, and, where macOS reports windows opening, a
window it adopts later that macOS did not report opening just
then, such as one it lost track of and finds again.
`"restored"` wins over `"returned"`, which wins over `"existing"`;
`"new"` is everything else, KiwiDesk's own windows included. A
pocketed window that comes back after its app was hidden, or after
KiwiDesk restarted, is `"returned"`. Where KiwiDesk has to wait for
macOS to report the window opening, the event can follow the
window's `focus_change` by up to half a second; it always comes
before that window's `window_destroyed`. Where macOS reports
windows opening, a window a Desktop switch reveals that KiwiDesk
never placed is `"existing"`. More reasons may be added, so match
the ones your callback handles.

A window re-shown after a `"closed"` destroy — an app whose close
hides the window and shows the same one again — is placed like a
new window; `"returned"` is a Desktop return, an unhide or a
session restore.

Its `window_created` reason is `"new"`, sent at once. Any other
window macOS reported opening while KiwiDesk was running, and
that it adopts or shows again later, is `"existing"`, also at once.

A bar callback that only cares about real lifecycle filters in
one line:

```lua
KiwiDesk.on("window_destroyed",
    function(id, app, space, reason)
        if reason ~= "closed" then return end
        KiwiDesk.exec("sketchybar --trigger window_closed")
    end)
```

A fast app that folds its windows before the switch is noticed
still reports `"vanished"`. A window closed *while its macOS
Desktop is off-screen* and its app keeps running is reported
`"closed"` when KiwiDesk next reads the Desktops — at the next
Desktop switch, or within about five seconds while any window is
away — so such a window fires two destroys, `"vanished"` then `"closed"`. A consumer that
keeps its own list re-queries on `desktop_change` (the pattern
in the sketchybar recipe).

A [`move_to_desktop_and_follow`](#move_to_desktop_and_follow) that
switches Desktop reports `"vanished"` whatever the WindowServer hosts
the window on, where it answers. `desktop` then names the Desktop you
sent the window to, which may already be on screen as the callback
runs.

## External Commands

Config callbacks run on KiwiDesk's main thread, so external
commands always run in the background.

### KiwiDesk.exec

**Expects:**

- `command` — a string, run via `/bin/sh -c`, so pipes, quoting,
  `&&`, and `$PATH` lookups work exactly as in a terminal.
- `callback` — an optional Lua function called once the command
  has exited, with:

| Argument | Type | Meaning |
|---|---|---|
| `code` | number | exit code (`0` = success) |
| `stdout` | string | everything written to stdout |
| `stderr` | string | everything written to stderr |

- `timeout` — an optional number of seconds. If the command has
  not exited by then, it receives SIGTERM and the callback is
  still invoked with the termination code. **Defaults to 30 s**
  when omitted. Pass `0` (or a negative number) for *no* limit.
- `dedup` — an optional boolean, **default `true`**. While an
  identical `command` string is already running, a second `exec`
  of it is skipped rather than spawning again —
  the shape a trigger-style poke such as `sketchybar --trigger …`
  wants. Pass `false` for commands that may run in parallel with
  an identical copy of themselves. A skipped call **does not
  invoke its callback** — no child ran.

**Does:** starts the command in the background and returns
immediately. Returns the child's pid (a number). If the config
reloads before the command finishes, the callback is dropped
silently.

A command that is not a non-empty string is refused: `nil` plus
the message.

A command that could not be started is refused the same way, with
the reason in the message. One skipped as a duplicate (see `dedup`)
returns `false` and no message, since nothing went wrong.

**Output cap:** stdout and stderr are each capped at ~1 MB.
Output beyond the cap is still read (so the child never blocks
writing), but the string delivered to the callback is truncated
and ends with `[output truncated at 1 MB]`.

**Quit policy:** exec children are fire-and-forget. When
KiwiDesk exits, running children are re-parented to launchd and
finish naturally — a `sketchybar --notify` hook completes even
if KiwiDesk quits first. The 30 s default `timeout` still bounds
each one; pass `timeout = 0` for a command that must run
indefinitely.

**Hanging hooks:** when the number of outstanding children
crosses 20, KiwiDesk logs a warning (`N exec children
outstanding — a hook command may be hanging`). The live count is
on `get_state().exec_running`. With the default `timeout` and
`dedup`, a permanently wedged receiver leaves at most one stuck
child per distinct command, reaped every 30 s.

The child's `PATH` gets `/opt/homebrew/bin` and `/usr/local/bin`
appended, so Homebrew tools (`sketchybar`, `borders`, …) resolve
even when KiwiDesk was launched from Finder.

**Example:**

```lua
-- Fire and forget:
KiwiDesk.exec("sketchybar --reload")

-- Read a command's output via the callback:
KiwiDesk.exec("defaults read -g AppleInterfaceStyle",
    function(code, out, err)
        dark = (code == 0 and out:match("Dark") ~= nil)
    end)

-- With a 5-second timeout:
KiwiDesk.exec("some-slow-tool", function(code, out, err)
    -- code is non-zero if killed by the watchdog
end, 5)

-- No limit (deliberately long-running), and opt out of dedup so
-- two identical copies can run at once:
KiwiDesk.exec("long-running-tool", nil, 0, false)
```

### os.execute

**Expects:** a command string, like standard Lua. Calling it with
no argument keeps its stdlib meaning ("is a shell available?")
and returns `true`.

**Does:** forwards the command to `KiwiDesk.exec` and returns
`true` **immediately** — it does *not* wait, and the return value
says nothing about whether the command succeeded. For the exit
code or output, use `KiwiDesk.exec` with a callback.

It inherits `KiwiDesk.exec`'s defaults: a 30 s timeout and
identical-command dedup. A long-running `os.execute` is killed
at 30 s — call `KiwiDesk.exec` directly with `timeout = 0` for
one that must run unbounded.

**Example:**

```lua
-- Fine: fire-and-forget side effect.
os.execute("open -a Spotify")

-- Wrong: the file is NOT guaranteed to exist yet here.
os.execute("touch /tmp/marker")
-- do_something("/tmp/marker")
```

### io.popen

**Expects:** n/a — any call is rejected.

**Does:** returns `nil` plus an explanatory message instead of a
file handle. `KiwiDesk.exec` with a callback delivers the same
output asynchronously.

**Example:**

```lua
-- Instead of: local h = io.popen("pmset -g batt")
KiwiDesk.exec("pmset -g batt", function(code, out)
    battery_info = out
end)
```

### os.exit

**Expects:** n/a — any call is a no-op with a log message.

**Does:** nothing. To restart KiwiDesk use `kiwidesk service restart` from a
terminal or a keybinding via `KiwiDesk.exec`.

Unlike the real `os.exit`, the stub **returns** — code after the
call keeps running. Halt a script with an explicit `return` or
`if/else`, never `os.exit()`.

## Startup Scripts

Commands at `init.lua` top level run on load and on
[reload](#reload_config); see
[External Commands](#external-commands) for `KiwiDesk.exec`
semantics. Any tiling commands at top level are applied before
profiles load, as base state.

**Example:**

```lua
-- Set base gaps; these apply before a profile loads.
KiwiDesk.set_gap_global(10)

-- Fire an async command at startup:
KiwiDesk.exec("sketchybar --reload")

-- Subscribe to an event:
KiwiDesk.on("space_change", function(space_id)
    print("Switched to space: " .. space_id)
end)
```

### reload_config

**Expects:** nothing.

**Does:** reads the configuration from disk again once the
calling function returns, running `init.lua`'s top level as at
launch.

**Example:**

```lua
KiwiDesk.bind("ctrl+alt+shift+r", function()
    KiwiDesk.reload_config()
end)
```

## Profiles & Screens

### save_profile, load_profile, delete_profile, set_default_profile

**Expects:**

- `save_profile(name)` — a name string; writes over the profile of
  that name if there is one.

  The Starter is never updated by a save: a save naming it is
  refused, so save under a new name.
- `load_profile(name)` — a name string.
- `delete_profile(name)` — a name string.
- `set_default_profile(name)` — a name string (sets the profile to
  load for this screen count when no exact match exists).
- `list_profiles()` — nothing.

**Does:**

- `save_profile` persists the current layout (gaps, modes,
  parameters, animations, window positions, and optionally a sparse
  keybinding override).

  :::unreleased
  Saved under any name but the loaded profile's, the profile also takes
  the shortcuts, rules, gestures and other values the loaded profile
  stores for itself, and has a look of its own or follows the shared
  look as that profile does. Another existing profile loses its own
  ones to them: the answer lists the kinds that went, `look` included,
  in `replaced_own_values` and the loaded profile, or `null`, in
  `own_values_from`. Such a save is refused where the loaded profile's
  file can't be read; one under a new name still works.
  :::
- `load_profile` switches to the named profile and makes its space
  list the authority (see *Space Reconciliation*).
- `delete_profile` removes the profile; deleting the last profile of
  a count reverts that count to its built-in Standard.
- `set_default_profile` marks a profile as the fallback for the
  connected screen count.
- `list_profiles` returns every profile by name.

`list_profiles` returns one `{name, screen_counts, default_counts}`
table per profile, sorted by name: `screen_counts` lists the screen
counts the profile knows, empty for a profile file that does not
read, and `default_counts` the counts it is this Mac's default for.

`save_profile` and `load_profile` also hand the connected screen
setup to that profile (see [Profile Screen
Setups](#profile-screen-setups)).

`set_default_profile` sets **this Mac's** default for the connected
screen count, or for the count its optional second argument names (a
whole number from 1), whatever counts the profile knows; a `nil` or
`""` name clears that count's default instead, as Settings ▸ Screens
▸ New screens' Ask each time does. It is stored in this Mac's own folder, so two Macs sharing a
profile folder keep their own. It accepts a profile that holds no
setup. Saving, deleting or claiming a setup never sets or moves a
default; deleting the default leaves its count with none.

`save_profile` works at
any screen count and adds the connected setup to the profile; where
another profile holds that setup, the profile keeps the screen count
and its arrangement without taking the setup.

**Example:**

```lua
KiwiDesk.save_profile("Developer Rig")
KiwiDesk.load_profile("Developer Rig")
KiwiDesk.delete_profile("Developer Rig")
KiwiDesk.set_default_profile("Developer Rig")
KiwiDesk.set_default_profile("Developer Rig", 1)
```

**Profiles are the single source of truth for tiling.** A profile
owns the gaps, per-space layout modes, layout parameters,
animations, mouse-resize behavior, and the space→screen
assignments — plus, optionally, **sparse keybinding and
window-rule overrides** that shadow the base only while the
profile is active. The global declarations live in `gui.json`
when GUI-managed, or in your hand-written `init.lua` otherwise.
`app_rules`, `float_rules`, and `ignore_rules` all have a
per-profile tier; profile bindings do not, since they select the
profile itself.

### get_profile_status

**Expects:** nothing.

**Does:** returns `name`, the loaded profile; `standard`, the
built-in Standard that runs in its place; and `isDirty`. `name` and
`standard` are `nil` where there is none. `isDirty` is `true` while
what runs is not a saved profile on screens it holds: a built-in
Standard, or a profile on screens it does not hold yet. A setting you
change live does not set it.

**Example:**

```lua
print(KiwiDesk.get_profile_status().name)
```

### rename_profile, copy_profile

:::unreleased
**Expects:** the name of a saved profile and a new name.

**Does:** `rename_profile` renames the profile. Desktop bindings made
in Settings follow; a `bind_profile_to_desktop` call in `init.lua`
still names the old one. `copy_profile` saves a copy of the profile's
file under the new name, without loading it; the copy holds no screen
setup until you load it with a screen count it knows, or give it one.
Both refuse a name another
profile has.

**Example:**

```lua
KiwiDesk.rename_profile("Desk", "Studio")
KiwiDesk.copy_profile("Studio", "Studio 2")
```
:::

### set_fallback_space

**Expects:** a space identifier (or `""` to clear back to the first
space).

**Does:** sets where windows land when their space goes —
`delete_space`, or a profile switch away from a hand-written
config with no profile or Standard live, which has nothing to
hold the space for. Without an explicit choice (or when the
chosen space doesn't exist in the profile), windows land in the
**first space** of the profile's ordered list.

**Example:**

```lua
KiwiDesk.set_fallback_space("mail")
```

### set_space_icon

**Expects:**

- A space identifier.
- An SF Symbol name, emoji, single character, or `""` to clear.

**Does:** sets a recognition icon next to the space name in the
Spaces list, Screens cards, and per-space shortcut rows. Icons ride
the profile like every other tiling setting.

:::unreleased
KiwiHub's Spaces side draws it before the Space's ID while
[`kiwihub.set_space_parts`](#kiwihubset_space_parts) includes
`"icon"`.
:::

**Example:**

```lua
KiwiDesk.set_space_icon("mail", "envelope")
KiwiDesk.set_space_icon("web", "🌐")
KiwiDesk.set_space_icon("chat", "")  -- clear
```

### bind_profile_to_desktop

**Expects:**

- A Desktop number, counted across every screen (1-based;
  fullscreen apps don't count) — [which
  count](spaces-and-desktops.md#how-desktops-are-numbered).
- A profile name.
- Optionally, the fingerprint of every screen in one screen
  setup, as `list_monitors` prints them.

**Does:** when that Desktop becomes current **on the main
screen** (the one with the menu bar), KiwiDesk loads the
bound profile — its spaces, layouts, and settings — provided
the binding and the profile are for the connected screen count;
otherwise
the binding stands aside, the current profile stays, and a
screen change picks by the connected screens instead. Desktops
without a binding keep whatever profile is active. A binding
takes effect when that Desktop next activates. With "Displays
have separate Spaces" off, or with a single screen, the main
screen's Desktop is *the* Desktop. In a hand-written config
the call lives in `init.lua`; when the config is GUI-managed,
bindings are edited in the Profiles section instead.

A GUI-managed config keeps its bindings on this Mac, in
`~/Library/Application Support/KiwiDesk/bindings.json`, and a
backup carries them. Such a binding follows its profile through a
rename ([Spaces and Desktops](spaces-and-desktops.md#a-binding-follows-its-desktop-not-its-number));
a call in `init.lua` names the profile again on every load, so
there the binding follows the name. Restored on another Mac, a
binding stays dormant until that Mac shows the Desktop it was
made on; one kept by Mission Control number attaches to that
number there.

A call binds the profile for all screen setups of its screen
count, and a Desktop holds one such profile per count: a second
call with a profile saved for another count adds beside the
first, and the one saved for as many screens as are connected
loads; a call with a profile of the same count replaces it. A
profile not saved yet replaces any other not saved yet.

Each binding is for one screen count. A call binds the profile for
every screen count it knows at that moment, one binding per count; a
count the profile learns later is not added. A profile not saved yet
is bound for the counts it knows once it is saved. A binding saved
before this release stays on the screen counts its profile knows
when KiwiDesk first loads it; one whose profile cannot be read then
takes the counts the profile knows once it can.

```lua
-- Desktop 3 docked and undocked: one profile per screen count,
-- for all setups.
KiwiDesk.bind_profile_to_desktop(3, "Laptop")
KiwiDesk.bind_profile_to_desktop(3, "Dual")
```

**Screen arguments bind a profile for one screen setup.** After
the profile, pass the fingerprint of every screen in that setup,
as `list_monitors` prints them; the binding then loads only while
exactly those screens are connected. A call replaces the entry of
the same screen count **and** the same scope, so per count a
Desktop holds one profile for all screen setups and one for each
setup named, each of the profile's own screen count. Which entry
loads, and that either loads over the profile that holds the
connected setup, is the binding rung of [Profile Screen
Setups](#profile-screen-setups).

```lua
-- Desktop 3 on two screens: "Dual" anywhere, "Studio" at the desk.
KiwiDesk.bind_profile_to_desktop(3, "Dual")
KiwiDesk.bind_profile_to_desktop(3, "Studio",
  "Built-in Retina Display:1512x982", "LG UltraFine:2560x1440")
```

**The number names the Desktop; it does not key the binding.**
KiwiDesk resolves the number you pass to the Desktop it
currently names and files the binding against that Desktop —
[Spaces and Desktops](spaces-and-desktops.md) has how a binding
survives Mission Control's renumbering. A number naming no
Desktop yet is remembered as a number and attaches when that
Desktop appears. A call in `init.lua` is re-resolved on every
load: if the Desktop you meant has moved, edit the number to
match what Mission Control shows.

**Example:**

```lua
KiwiDesk.bind_profile_to_desktop(1, "Developer Rig")
KiwiDesk.bind_profile_to_desktop(2, "Creator Studio")
```

:::unreleased
### unbind_profile_from_desktop

**Expects:**

- A Desktop number, as `bind_profile_to_desktop` takes it.
- Optionally, a screen count, or the fingerprint of every screen in
  one screen setup.

**Does:** removes the Desktop's bindings: all of them, only the one
for that screen count, or only those for that screen setup. A count
leaves bindings for a single screen setup in place. The profile that
is loaded stays. It fails where the Desktop has no such binding. A
reload brings back the bindings set in Settings or in `init.lua`.

**Example:**

```lua
KiwiDesk.unbind_profile_from_desktop(2)
KiwiDesk.unbind_profile_from_desktop(2, 1)  -- for one screen
```
:::

### Space Reconciliation

**A space is its name; every profile owns what it holds.** Two
profiles can each define a space called `1` — or `Work` — and it
is one space: across a switch between them it stays live and
takes the incoming profile's settings, and each profile's record
below decides which of the windows it knows go there. The name
is how you address a space (`focus_space 1` means "space 1 of the
profile I'm in"); give two spaces different names to keep them
apart.

**Switching profiles remembers where your windows were.** When
you switch away, KiwiDesk files which space each window was in
under the profile you are leaving; when you switch back, it puts
them back.

A window the incoming profile has never seen — opened while
another profile was up — stays where it is: in a space the
profile declares, or in its own space, now held, when the profile
does not declare it (below).

This happens on any profile CHANGE — an explicit `load_profile`,
a Desktop binding swapping profiles under you, or a screen
change that resolves a different profile. Re-applying the
profile that is *already* live changes nothing, so a reconnect
that lands on the same profile leaves your layout alone.

The record is per session and is not written to disk.

**A screen change holds a gone screen's spaces.** When a screen
change resolves a different profile, a space that lived on a
screen no longer connected — pinned there or placed there — and
still holds windows on any
Desktop is *held* instead of pruned: it stays live on a remaining
screen, and where the incoming profile declares its name it takes
the next number past the highest live one. A
profile or Standard that later applies and declares a held
space's current number moves it past the highest live number
again. A held space keeps its icon and mode — `reload_config`
does not reset its mode
([#1507](https://github.com/KiwiCanopy/KiwiDesk/issues/1507)).

**Every switch holds what it does not name.** The same hold runs
on every profile CHANGE — `load_profile` of another profile, a
Desktop binding, a screen change, or a built-in Standard taking
over — for every live space the incoming profile or Standard does
not declare by name and that still holds windows, whether its
screen left or stayed. An empty one is dropped. A space held
while its screen stayed goes home when the arrangement it left
applies again and declares its original name, as below. Switching
away from a hand-written `init.lua` with no profile or Standard
live holds only a gone screen's spaces, and forwards the rest to
the fallback space
([#1790](https://github.com/KiwiCanopy/KiwiDesk/issues/1790)).

A held space wears a two-screen marker in the Space Bar. A temporary
space held this way comes back temporary.

Held spaces keep their order: when a switch holds them, a
numbered held space after a renumbered one is renumbered past it
too, even where its own name is free, and a later renumber keeps
the Space Bar in that order
([#1664](https://github.com/KiwiCanopy/KiwiDesk/issues/1664)).

Once its screen is back, a held space goes home when the
arrangement then live is the one it left — the same profile, or
the same Standard — and declares its original name: everything in
it moves into that space, which takes the returning arrangement's
mode, and the hold ends. This includes a reconnect that keeps the
live profile. With a different arrangement, or the name
undeclared, it stays held, pinned back to its screen. With a
hand-written `init.lua` and no profile for the connected
screens, a reconnect only places spaces, and a held space stays
held.

:::unreleased
When a held space goes home, its windows keep the order, Track columns
and sizes they have in it, behind any window the space with its
original name already holds. If the profile gives that space another
layout, the order stays and the columns and sizes go. If the held space
took another number meanwhile, a window that is hidden, minimized or on
another macOS Desktop at that moment comes back without its place,
column and size.
:::

A window the incoming profile remembers in one of its own spaces
goes there, even out of a held space; a held space keeps only
the windows that profile has never seen, and is dropped once
empty.

If that move takes the focused window out of the active space and
leaves the space empty, KiwiDesk switches to the space the window
went to and focuses it ([#3191](https://github.com/KiwiCanopy/KiwiDesk/issues/3191)).

A held space is dropped once no window is left in it on any
Desktop, and by `delete_space`, which forwards its windows to the
fallback space; resetting every setting ends every hold. A
`load_profile` does not end one: its prune drops only the empty
spaces the profile does not declare. `save_profile`, the
`gui.json` space list and pins and the per-profile record above
never include one.

Held spaces survive a KiwiDesk restart, an update and a crash:
every session snapshot records them, and a held space whose
screen is connected at launch goes home at once by the rule
above. A held space whose windows were all closed meanwhile
ends by the rule above once macOS confirms they are gone, and a
restart of the Mac ends every hold
([#1646](https://github.com/KiwiCanopy/KiwiDesk/issues/1646)).

### Profile Screen Setups

A profile covers concrete **screen setups** — each a list of screen
fingerprints.

Each setup lists its screens in the order that numbers them, and
the profile's Screen pins name a screen by that number, so the
setups of one screen count share one set of pins ([Profile JSON
Format](#profile-json-format)).

Updating a profile while a new combination is connected
teaches it that combination. When screens change, KiwiDesk resolves
in this order:

1. **Desktop binding** — a profile bound to the Desktop your main
   screen is on for the connected screen count
   ([bind_profile_to_desktop](#bind_profile_to_desktop)); a binding
   that cannot fire stands aside.
2. **Exact match** — a profile stores exactly the connected screens
   → loaded clean.
3. **Count default** — the default for that screen count → loaded
   with the dirty flag.

   The default is this Mac's, set by `set_default_profile` or
   **make default**. Loading it once the screens settle saves the
   connected screens' numbering under it, so it loads clean from
   then on.

   Any profile can be a count's default, also one never used with
   that many screens: it loads without asking, its Spaces placed as
   [suggested](#the-suggested-arrangement), and saves nothing until
   you save it. A default stays after every setup of its count is
   forgotten from its profile. It loads ahead of a profile saved
   for this many screens but not these screens.
4. **No default** — no profile holds these screens and this Mac has
   no default for the count → the built-in Standard composes; screens
   beyond its plan each get one space, so no screen is ever blank.

   With no default, a GUI-managed config asks in the **New Screen
   Setup** window which profile these screens use and, with more
   than one screen, which screen is which number and where each
   Space goes, every time a setup no profile holds connects —
   never on a same-count reconnect such as a wake. Until you answer,
   the profile last used on this Mac with that many screens runs,
   else the profile running now, else the Standard above — dirty,
   without taking the setup, its Spaces placed as
   [suggested](#the-suggested-arrangement). The window lists every
   profile. **Use** saves the setup, in the numbers the window
   shows, under the profile, with the arrangement it shows as the
   profile's Screen pins for that many screens, and takes the setup
   from any other holder, as `load_profile` does. **Copy…** starts
   a new profile with the arrangement the window shows; picking
   another profile in the window drops the moves made so far.
   **Later** saves nothing and runs what the window shows for the
   session on these screens, until a profile is loaded or the
   arrangement is saved. A profile counts
   as last used when `load_profile` or the Profiles page loads it,
   when a new name is saved, or when the window's Use takes it —
   never when a Desktop binding, a default or a screen change loads
   it. When screens connect and a Desktop binding loads a profile
   that holds no setup for them, and no other profile holds them,
   the window offers only Use and Later; a binding's load on a
   Desktop switch never asks. While the first-launch tour is open
   the window waits for the next connection. Settings ▸ Screens ▸
   **New screens** sets or clears this Mac's default for the
   connected count.

   The Standard only *owns tiling* when the config is GUI-managed: a
   `gui.json` sidecar exists *and* `init.lua` holds no code touching
   the managed vocabulary. With a hand-written — or hybrid — config,
   your Lua-declared tiling stays authoritative and spaces are only
   placed on screens by their Screen pins.

   A space with no Screen pin follows the main screen.

In the New Screen Setup window, Use and Later move Spaces only
while the profile has no Screen pins for that many screens; once
it has them, they keep them, only the screen numbers change, and
an arrangement other than the stored one is refused. Copy… still
starts from the moves made in the window.

On a setup of its count it does not hold — a count default, the
profile last used with the count until the New Screen Setup window
is answered, or the live profile staying on after a screen change —
a profile numbers
the screens left to right, ties top to bottom, and its Screen pins
apply in that order.

A setup it does not hold keeps the numbers of the screens it
shares with one it does. With more screens than its count — the
live profile staying on after a screen joins — a setup that
contains every screen of one the profile holds keeps those
screens' numbers, the first such setup if several, and the other
screens take the next numbers. At its count, the stored setup
sharing the most screens keeps theirs, the first stored on a tie,
and each new screen takes a number none of them holds. New
screens go left to right, ties top to bottom; a setup sharing no
screen is numbered left to right.

Within the binding rung, a profile bound for exactly the connected
screen setup comes before one bound for all screen setups.

Every space always resolves to a screen: its Screen pin, else the
main screen. A space made by an act — `create_space`,
`focus_space` or `move_to_space` naming a new id — is pinned where
it was made ([`create_space`](#create_space)). An `init.lua` that
relied on numbered placement keeps a space on another screen with
a pin, numbered as Screen N:

```lua
KiwiDesk.pin_space_to_display(5, 2)   -- space 5 on Screen 2
```

And every screen keeps at least one space: whatever leaves a
screen empty — a pin, a moved or deleted space, a profile loaded
onto screens it was not saved for — KiwiDesk seeds one numbered
space there, in the layout the starter setup would open that
screen in. No file learns the seed until you save; `init.lua`
never does.

While a profile or a Standard is live, that seed is a temporary
Space (#3802): a Settings Save leaves it out, and `save_profile`
adds it only when it creates a profile, never when it saves over
an existing one (#3807). It is held when its screen is unplugged
while it holds windows, and an empty one goes with its screen.

Explicitly loading a profile whose stored sets don't cover the
connected screens works, but the state loads *dirty* until you
update the profile on this hardware or return to a covered set.

Its Screen pins are kept for the screen counts it was saved for. On
a count it was not saved for, its Spaces take the suggested
arrangement.

#### The suggested arrangement

A profile on a screen count it has no arrangement for places its
Spaces from the saved setup sharing the most connected screens (the
nearer count on a tie):

- A Space pinned to a screen that is still connected stays on that
  screen.
- A Space pinned to a screen that is missing goes to Screen 1, in
  the profile's Space order.
- A Space with no pin stays unpinned.
- An extra screen gets one new Space, as any empty screen does.
- With no saved screen connected, a Space keeps its number where
  that many screens exist, else goes to Screen 1.

A Space with no pin shows on the main screen at every count.

When the screen of the focused window is unplugged, that window's
Space becomes the active Space on the screen it lands on, unless you
click or a command moves the focus before the change settles.

When a screen connects, the active Space stays active on whichever
screen it lands on. A screen that comes back shows the Spaces it
showed before the unplug in every other area, unless you click or a
command moves the focus before the change settles. A Desktop binding
still decides which profile loads. An active Space that profile does
not name is held while it has windows, and the screen shows one of the
profile's own. Where the profile puts the focused window back in
another of its Spaces, that Space becomes the active one.

Pins of the suggestion take a whole screen. `save_profile`, a
Settings Save, the New Screen Setup window's Use, or moving a setup
of that count to the profile on the Profiles page stores the
arrangement for that many screens ([One profile, every screen
count](spaces-and-desktops.md#one-profile-every-screen-count)). Forgetting the last saved setup of a screen count
forgets that count's arrangement — its Screen pins, splits and
per-screen bar values — unless the profile knows no other count.

A screen setup belongs to one profile. `save_profile` (unless
another profile owns the set), `load_profile` of a profile saved
for as many screens, and creating a profile hand the connected set
to that profile and remove it from every other
profile.

:::unreleased
[`claim_monitor_set`](#claim_monitor_set) hands one over too.
:::

A set a profile takes keeps the order its previous owner stored and
carries none of that owner's pins; the profile that takes it applies
its own.

When that took the set
from another profile, the command returns the names and why:
`{"taken_from": ["Work"], "reason": "…"}`; otherwise it returns
nothing.

:::unreleased
A save over another existing profile can answer with more
([`save_profile`](#save_profile-load_profile-delete_profile-set_default_profile)).
:::

:::unreleased
Where that other profile's file can't be written, the profile is still
saved or loaded, and the command returns an error that starts with
`saved:` or `loaded:` and names the profile that kept the set.
:::

The first start after updating, and restoring a
backup, settle every set several profiles hold onto the one that
loads it today (the alphabetically first). After that, start-up, a
screen change and a Desktop binding never move a set, so two
hand-edited profiles that hold the same set still resolve as
before. A profile left with no set is *dormant*:
its file keeps `"monitor_sets": []` beside the count it knows, it is
never picked by its screens (a Desktop binding still loads it), it
still loads by name, and it takes a set back on its next load.

A dormant profile that is its count's default stays the default,
and loads for that count's screens when no profile holds them.

#### list_monitor_sets, forget_monitor_set

**Expects:**

- `list_monitor_sets()` — nothing.
- `forget_monitor_set(screen, …)` — every screen fingerprint of one
  stored setup (`Name:WxH`, as `list_monitor_sets` and
  `list_monitors` print them), in any order.

**Does:**

- `list_monitor_sets` returns every stored setup as
  `{screens, profile, connected, last_of_profile}`, where
  `last_of_profile` says the setup is its profile's only one. The
  connected setup comes first, then the rest by screen count, then
  by the screens' names, as Settings ▸ Profiles ▸ **Known screen
  setups** lists them.

  Each row also carries `screen_counts`, the screen counts its
  profile knows.
- `forget_monitor_set` removes that exact combination from the
  profile holding it; every other setup, including
  ones sharing a screen, stays. A binding kept in `bindings.json`
  loses its entry for that setup, and one left with no entry goes;
  a `bind_profile_to_desktop` call in `init.lua` stays as written.
  The profile drops its per-screen bar edges for screens none of
  its remaining setups and no connected screen holds. A profile left with no setup goes dormant and, if it was
  the count's default, loses the flag with nobody taking it. It
  returns `{"forgotten_from": ["Cowork"]}`.
- It refuses the connected setup (`reason: "connected_setup"`) and
  a setup no profile holds (`reason: "unknown_setup"`). Settings ▸
  Profiles ▸ **Known screen setups** does the same.

`forget_monitor_set` also drops the bars' per-screen visibilities
(`space_bar.visibility_override`, each layout's
`app_bar.visibility_override`)
for the screens whose edges it drops.

`forget_monitor_set` leaves the profile's Screen pins as they are:
they belong to its screen numbers, which its other setups share.

**Example:**

```lua
KiwiDesk.forget_monitor_set("Built-in Retina Display:1512x982",
    "BenQ GW2480:1920x1080")
```

#### claim_monitor_set

:::unreleased
**Expects:** a profile's name, then every screen fingerprint of one
setup, in any order.

**Does:** gives a stored setup, or the connected one, to that profile,
as adding it on the Profiles page does. A setup belongs to one
profile, so the profile that had it loses it, and the returned
`taken_from` names that profile. A profile that did not know the
setup's screen count learns it and keeps it. Claiming the connected
setup ends unsaved screen numbers, and claiming it for the loaded
profile puts its saved pins back. A setup no profile holds is refused
(`reason: "unknown_setup"`).

**Example:**

```lua
KiwiDesk.claim_monitor_set("Desk", "BenQ GW2480:1920x1080")
```
:::

### Profile JSON Format

Profiles live as JSON files in `~/.config/KiwiDesk/profiles/` and are
meant to be readable (and hand-editable — reload with `load_profile`).
Keys mirror the Lua API: the command name with the `set_` verb
stripped, grouped by namespace — `set_gap_override` becomes
`gap.override`, `bsp.set_ratio_h` becomes `layout.bsp.ratio_h`.

**Example:**

```jsonc
{
  "name": "Desk One",
  "monitor_sets": [
    { "monitors": ["Built-in Retina Display:1728x1117"] }
  ],
  "space_monitor_map": { "2": ["1/1"] },  // unlisted: main screen
  "fallback_space": "1",      // rehome target
  "saved_at": "2026-07-04T12:00:00Z",
  "settings": {
        "drag": {
      "ghost": { "enabled": false },
      "drop_zone": { "enabled": true }
    },
    "gap": {
      "global": {
        "inner": { "horizontal": 20, "vertical": 20 },
        "outer": {
          "top": 20, "bottom": 20, "left": 20, "right": 20
        }
      },
      "override": {}              // per space id
    },
    "layout": {
      "bsp": {
        "new_window_placement": "after_focused",
        "ratio_h": 0.5,
        "ratio_v": 0.5,
        "strategy": "alternating"
      },
      "grid": { "columns": 3, "rows": 2, "type": "dynamic",
                "fill_empty_cells": true,
                "split_direction": "horizontal",
                "new_window_placement": "last" },
      "monocle": { "orientation": "horizontal",
                   "app_bar": { "visibility": "always",
                                "active_indicator": "edge_mark" } },
      "scroll": { "anchor": "follow", "slot_size": 0,
                  "new_window_placement": "after_focused" },
      "stack": { "master_count": 1, "master_ratio": 0.6,
                 "new_window_placement": "first" }
    },
    "min_window_size": {          // per layout, in pt
      "bsp": { "height": 300, "width": 300 },
      "floating": { "height": 300, "width": 300 },
      "grid": { "height": 160, "width": 220 },
      "scrolling": { "height": 300, "width": 300 },
      "stack": { "height": 300, "width": 300 },
      "track": { "height": 300, "width": 300 }
    },
    "new_window_placement_override": {},  // per space id
    "space": { "icon": { "2": "envelope" } }  // per space id
  },
  "space_modes": { "1": "stack", "2": "bsp" },
  // Optional sparse keybinding override (see Config
  // cascade): only the layers/rows this profile changes.
  // Omit the key entirely to inherit the base shortcuts.
  "layers": [
    {
      "name": "default",
      "bindings": [
        { "combo": "alt+h", "lua": "KiwiDesk.focus(\"left\")",
          "kind": "custom", "label": "" }
      ]
    }
  ]
}
```

`space_monitor_map` sits at the profile's top level, beside
`monitor_sets`, and pins each Space to a screen NUMBER. A monitor
set lists its screens in the order that numbers them, so Screen 1
is the first fingerprint in `monitors`, and the sets of one screen
count share that count's pins.

Each Space holds a list of numbers, at most one per screen count:
`"2": ["2/2"]` pins Space 2 to Screen 2 of two screens, `"3":
["1/1", "2/1#2"]` pins Space 3 to the only screen at one screen and
to area 2 of Screen 1 at two. A stored number is `C/N`, or `C/N#id`
for an area, C the screen count. A dormant profile keeps
`"screen_counts"`, the counts it knows with no setup, where it kept
`"monitor_count"`. A file an older release wrote crosses on its
first read, each number taking the profile's screen count.

Reorder `monitors` to renumber
the screens. A file written by an older release crosses on its
first read, numbering each screen by its place in the set's
`monitors`; where two sets pinned one Space differently, the first
set in `monitor_sets` keeps its pin.

`lens_reach` leaves [KiwiVision lenses](#kiwivisiontoggle) out of
the profile. It maps a lens name, in lower case, to `false`:
`"lens_reach": { "writing": false }`. A lens the key does not name
reaches the profile, and without the key every lens does.

`lineups` lists the profile's stored
[lineups](#define_lineup--delete_lineup), each
`{ "name": …, "icon": …, "count": 2, "spaces": { "1": "1",
"2#1": "4" }, "focus": "2#1" }`: `count` is the screen count, and
each key in `spaces` is a screen number, or `N#id` for one of its
areas, under that count; `focus` is the key of the cell that takes
the focus. `icon` and `focus` are optional. Two lineups of one
name, a key that is no number, a Space in two cells, or a `focus`
that is none of the cells make the whole profile unreadable.
Deleting a Space drops its cell, and a `focus` on it; renaming it
renames the cell. Merging two areas moves the cell of the area that
goes, and a `focus` on it, to the one that stays; where both hold a
cell, the left or top one's Space is kept. Forgetting a screen count's last
setup drops that count's lineups. Settings ▸ Spaces edits the stored
lineups and does not list `define_lineup`'s; in a Lua-owned setup it
lists both, read-only. A Save writes none of `define_lineup`'s.

### macOS Desktops (Mission Control)

KiwiDesk's spaces are its own, independent of Mission Control's
Desktops; how the two nest, which screen chooses the profile,
what a Desktop remembers and how a binding survives renumbering
are in [Spaces and Desktops](spaces-and-desktops.md). The Lua
verbs: `bind_profile_to_desktop` (above) gives a Desktop its
own profile, and a switch by `focus_desktop` or
`move_to_desktop_and_follow` loads a bound profile like a swipe
does; `move_to_desktop` and `move_to_desktop_and_follow` are the
only KiwiDesk verbs that move a window between Desktops.

The Desktop you are on is `kiwidesk get_state`'s `desktop`
field, and a switch reports on the `desktop_change` event; a
secondary screen's own switch reports with `monitor` ≥ 2 and
never selects a profile. A remembered space the (possibly just
swapped) profile no longer has takes the exit of a Desktop
never visited ([Every Desktop keeps its own
Space](spaces-and-desktops.md#every-desktop-keeps-its-own-space-and-its-own-windows)).

## Animations, Sleep & Wake

### animations.set_duration

**Expects:** a number (milliseconds, clamped 50–1000).

**Does:** sets the general animation duration for window moves
and layout reflowing ([Animation Cascade](#animation-cascade)).

It also paces a window changing state — floating, maximizing — and
the brief pocket's plate, which flies for twice this duration,
between 0.2 and 0.8 seconds
([`set_on_state_change`](#animationsset_on_state_change)).

**Example:**

```lua
animations.set_duration(150)
```

### animations.set_scroll_duration

**Expects:** a number (milliseconds, clamped 50–1000).

**Does:** sets the scrolling-layout focus-shift duration, a knob
independent of `set_duration` ([Animation Cascade](#animation-cascade)).

**Example:**

```lua
animations.set_scroll_duration(150)
```

### animations.set_size_policy

**Expects:** `"smooth"` (default) or `"mid_slide"`.

**Does:** picks how a window's size is applied while it animates
(#47, #593). Engine-only and **not persisted** to a profile — an
expert knob like the bars' `dim_factor`, Lua-only and absent
from Settings. Set it from `init.lua` to make an override stick
across launches.

- `"smooth"` (default) — a growing axis follows the animation
  continuously. By default the size updates **per screen
  tick** (matching the position channel, on any refresh rate),
  so slow-AX apps (Electron/WebKit: VS Code, Slack, Discord,
  Chrome) reflow once per frame; `animations.set_size_rate` can
  throttle that.
- `"mid_slide"` — a growing axis holds its start size, then
  grows in a single frame at halfway, where the ongoing slide
  masks the jump. Slow-AX apps reflow exactly once. Drop to this
  for an app that can't keep pace with `"smooth"`.

Shrinking splits by *what else is moving*, and only under
`"smooth"`:

- When every window in the change is being animated — a
  `resize` press, a ratio, gap or `min_window_size` edit — a
  shrinking axis follows the animation too, so the edge two
  panes share slides instead of jumping.
- When something is placed at its final size in one frame, a
  shrinking axis takes its target on the first frame. This
  covers window open and close, mode and space changes, and a
  **mouse resize**, where the window you dragged is already
  where you left it when the rest catches up.

- A window changing state follows the animation whatever else
  moves, unless a window opens in the same change
  ([`animations.set_on_state_change`](#animationsset_on_state_change)).

Under `"mid_slide"` a shrinking axis always takes the first
frame. Either way the exact target lands on the settle frame.

**Example:**

```lua
-- fall back to the legacy sizing for a stubborn app
animations.set_size_policy("mid_slide")
```

### animations.set_size_rate

**Expects:** a number (hertz, clamped 1–120). `0` or negative
restores the default **per-tick** behavior (no throttle).

**Does:** caps how often the `"smooth"` policy emits a size-set,
bounding a slow-AX app's reflow load. By default the size
follows the screen refresh (per-tick); set a lower rate only if
a heavy app falls behind. It caps both directions. No effect
under `"mid_slide"`. Engine-only, not persisted (#47, #593).

**Example:**

```lua
animations.set_size_rate(30)   -- throttle a heavy app
animations.set_size_rate(0)    -- back to per-tick default
```

### animations.set_on_scrolling

**Expects:** `true` or `false` (default `true`).

**Does:** enables or disables the layout slide as focus moves
within a Scrolling space.

While the slide runs, a window the pan merely *reveals* — one
already sitting at its final frame, pinned at the top screen
border or at an edge walled by a neighboring screen — is brought
to the front only when the pan settles. A window whose own frame
moves — sliding in from an open edge's void, or traveling to its
resting position under a `start`/`center`/`end` anchor — and the
focus handoff after closing a window raise immediately, riding
in on top. The trade: during a stationary reveal (one animation
length, 50–1000 ms) keystrokes still reach the previously
focused app. Global hotkeys are unaffected (they reach KiwiDesk
regardless of the key app), and with the slide disabled focus
transfers instantly. See the
[accepted limitations](accepted-limitations.md) table.

**Example:**

```lua
animations.set_on_scrolling(true)
```

### animations.set_on_window_resize

**Expects:** `true` or `false` (default `true`).

**Does:** enables or disables animation on window resizes (split-ratio
changes, mouse-resize settle).

A floating window whose app holds its aspect ratio
([`resize`](#resize)) resizes instantly whatever this says (#2973).

**Example:**

```lua
animations.set_on_window_resize(true)
```

### animations.set_on_window_swap

**Expects:** `true` or `false` (default `true`).

**Does:** enables or disables animation when swapping two tiles.

**Example:**

```lua
animations.set_on_window_swap(true)
```

### animations.set_on_relayout

**Expects:** `true` or `false` (default `true`).

**Does:** enables or disables animation on the layout reflow when a
window opens/closes, the mode switches, or a gap/layout parameter
changes.

**Example:**

```lua
animations.set_on_relayout(true)
```

### animations.set_on_state_change

**Expects:** `true` or `false` (default `true`).

**Does:** enables or disables animation for a window changing
state: floating and tiling back, maximizing and returning, and
going into the Pocket and out. Floating and maximizing spring the
window to its new frame, size included. Going into the Pocket or
out shows a brief pocket instead: it appears on the screen, a
plate with the app's icon flies between it and the window,
it nods and fades out, while the window itself leaves and comes
back in one move. Under
Reduce Motion nothing animates. The windows around it, and a window
float rules make floating, follow
[`set_on_relayout`](#animationsset_on_relayout).

[`center_floating`](#center_floating) follows it too, and so does
[`size_floating`](#size_floating).

[`kiwishelf.set_pocket_edge`](#kiwishelfset_pocket_edge) and
[`kiwishelf.set_pocket_position`](#kiwishelfset_pocket_position)
place the pocket the plate flies to. That pocket lights as the window
goes in or out, and nods as one lands in it.

Under `"always"` and `"auto"`
([`kiwishelf.set_pocket_visibility`](#kiwishelfset_pocket_visibility))
it is the pocket that stays, which comes up out of its handle where
it rests as one; under `"hidden"` a pocket that slides out of its
edge and moves no bar.

**Example:**

```lua
animations.set_on_state_change(true)
```

### Retired Monocle flip verbs

`animations.set_on_monocle_focus` and
`animations.set_monocle_flip_duration` are retired → nothing: a
Monocle focus change brings the window to the front and plays no
flip. A call in `init.lua` is reported in Config Issues; over the
CLI each fails with `…: a Monocle focus change is a raise and
plays no flip`. A saved profile's stored values are dropped on its
next write.

### animations.set_on_expand, animations.set_expand_duration

**Expects:**

- `set_on_expand(bool)` — `true` or `false` (default `true`).
- `set_expand_duration(ms)` — a number (milliseconds: 500–2000;
  default `1000`). A value above `0` outside the band is
  clamped to it.

The default is the Medium speed's
([Animation Cascade](#animation-cascade)).

`set_expand_duration(0)` and below are refused; turn the expand off with
`set_on_expand(false)`. A saved profile, look or backup storing `0`
or below is read as the expand off at its default length.

**Does:** the KiwiShelf expand when you switch Spaces: a bar
sharing a shelf grows out of the other bar and shrinks back into
it, a bar on an edge of its own fades in and out, the App Bar's row
dissolves to the new Space's, and the bars glide to their new
places. Off, they move at once. It is not under the
window-animation switches, and it plays with Reduce Motion on too.

KiwiDesk's own Off
([`animations.set_reduce_motion`](#animationsset_reduce_motion))
stops it.

The switch is Bars & Pocket ▸ KiwiShelf ▸ When a bar is out of view ▸
Durations ▸ Animate the expand in Settings; the length is Lua-only.

`animations.set_on_shelf` and `animations.set_shelf_duration` are
retired → these two; a saved profile, look or backup carrying the
old names is renamed on its next read.

**Example:**

```lua
animations.set_expand_duration(1500)
```

### animations.set_reveal_duration

**Expects:** milliseconds: 150–800 (default `400`). A value above
`0` outside the band is clamped to it.

**Does:** how long a hidden bar takes to come in, whichever
[`kiwishelf.set_reveal_style`](#kiwishelfset_reveal_style) it plays;
it goes back out in a little less. It plays with Reduce Motion on
too.

KiwiDesk's own Off
([`animations.set_reduce_motion`](#animationsset_reduce_motion))
stops it.

`set_reveal_duration(0)` and below are refused; turn the reveal off with
[`animations.set_on_reveal(false)`](#animationsset_on_reveal). A
saved profile, look or backup storing `0` or below is read as the
reveal off at its default length.

**Example:**

```lua
animations.set_reveal_duration(600)
```

### animations.set_on_reveal

**Expects:** `true` or `false` (default `true`).

**Does:** a hidden bar's reveal. Off, the bar shows and hides at once.
It plays with macOS's Reduce Motion on too, and KiwiDesk's own Off
([`animations.set_reduce_motion`](#animationsset_reduce_motion)) stops
it. In Settings it is Bars & Pocket ▸ KiwiShelf ▸ When a bar is out of
view ▸ Durations ▸ Animate the reveal; the length,
`animations.set_reveal_duration`, is Lua-only.

**Example:**

```lua
animations.set_on_reveal(false)
```

### animations.set_on_peek

**Expects:** `true` or `false` (default `true`).

**Does:** the bars' peeks: the short fade of what a bar item shows
on hover — a label, or a collapsed Space's list — and a list a
click opens growing out of its item — a bar's "+n", a glyph or App
Bar item standing for several windows, the overflow mark's "+n" —
and back, fading as it retracts. Off, both show and hide at once.
With Reduce Motion on, a list cross-fades in place instead of
growing, unless this is off. Lua-only: no Settings row
turns it off.

**Example:**

```lua
animations.set_on_peek(false)
```

### animations.set_reduce_motion

**Expects:** `true` or `false` (default `false`).

**Does:** KiwiDesk's own Reduce Motion, in every profile: while it
is on, the windows, the bars and the marks on windows move as they
do with Reduce Motion on in macOS — windows move at once, a
`"slide"` Space switch shows the Space, the KiwiVision fade is
instant. It also stops a hidden bar's reveal and the KiwiShelf
expand, which macOS's Reduce Motion lets play. KiwiHub, the plates
that name a Space, a layout or a Desktop, the slow-boot notice and
KiwiDesk's other windows appear and leave at once, without their
fades; one already on screen keeps its motion until it next shows.
No length changes, so turning it off brings back the same pace. The
Settings window follows macOS's setting alone.

It is the **Off** of **Looks &amp; Animations ▸ Animations ▸
Animation speed**, which Simple shows too. The setting is app-wide,
stored in `gui.json` as `animations.reduce_motion`; the verb changes
the running value only. Each profile's own switches, such as
**Animate windows**, are apart from it and saved with that profile
([Animation Cascade](#animation-cascade)).

**Example:**

```lua
animations.set_reduce_motion(true)
```

### enable_wake_restore, set_wake_restore_delay

**Expects:**

- `enable_wake_restore(bool)` — `true` or `false`.
- `set_wake_restore_delay(ms)` — a number (milliseconds).

**Does:** when `true`, restores window positions and focus after
the machine wakes from sleep or the screen unlocks, after the
specified delay (default 1500 ms). The restore is skipped when
the screen setup changed while the machine was away (undock,
screen power-off); the screen-change profile resolution wins
instead. A restore that does run finishes with a full retile,
like any space switch, and focuses the remembered window —
raises it and activates its app — so shortcuts act on it
immediately. If that window is gone, focus follows whatever
macOS brought to the front at unlock.

**Example:**

```lua
KiwiDesk.enable_wake_restore(true)
KiwiDesk.set_wake_restore_delay(1500)
```

### Animation Cascade

**Profiles own the animation switches.** Like every other tiling
setting, the `animations.set_on_*` switches are saved in a profile.
When a profile is bound to a macOS Desktop
(`bind_profile_to_desktop`), switching to that Desktop loads the
profile and **replaces** the live settings, so those calls in
`init.lua` apply only until a bound profile activates. To make a
switch stick on a bound Desktop, set it and re-save that profile
(or edit the profile JSON).

With a GUI-managed configuration the switches are part of the
look: a profile using the shared look runs the shared look's
switches, and a profile with its own look keeps its own. A saved
look carries them; a bundled look carries none, so applying one
leaves them unchanged.

**The four lengths are app-wide**, in no profile and no look:
`animations.set_duration`, `set_scroll_duration`,
`set_expand_duration` and `set_reveal_duration`, none of which has
a Settings row. A GUI-managed setup takes them once from the first
saved profile it loads after the update, keeps them in `gui.json`'s
`animations` group, and drops them from every profile file. A verb
changes the running value only: it never reaches `gui.json`. In a
Lua-owned setup, `init.lua` is where they are kept; **Adopt into
Visual Editor…** keeps the values it set.

**Animation speed** in **Looks &amp; Animations ▸ Animations** sets
them in Settings, with
[`set_space_slide_duration`](#set_space_slide_duration) and
[`kiwivision.set_fade_duration`](#kiwivisionset_fade_duration): each
speed writes one table of the six lengths to `gui.json` at once, in
ms, and the speed shown is the one whose table matches the current
lengths. Lengths that match no table, as a Lua call leaves them, read
as custom, with no speed picked. With a Lua-owned `init.lua` the
control is greyed.

| Length | Fast | Medium | Slow | Very Slow |
|---|---|---|---|---|
| `set_duration` | 100 | 200 | 300 | 400 |
| `set_scroll_duration` | 100 | 200 | 300 | 400 |
| `set_expand_duration` | 500 | 1000 | 1500 | 2000 |
| `set_reveal_duration` | 200 | 400 | 600 | 800 |
| `set_space_slide_duration` | 200 | 400 | 600 | 800 |
| `kiwivision.set_fade_duration` | 200 | 400 | 600 | 800 |

Medium's lengths are the defaults. On the update, a GUI-managed
setup still on all six of the last release's defaults (150, 150,
750, 300, 300 and 300) moves to Medium, a length its profile left
out counting as that default; any other length is kept and reads
as custom.

Its **Off** is
[`animations.set_reduce_motion`](#animationsset_reduce_motion), which
leaves the six lengths alone; picking a speed turns it off.

### Quit & Restart

Quitting KiwiDesk saves the current arrangement — window order
per space, focus, and the active space — and restores it on the
next launch. After the restore, KiwiDesk lands on the space of
the window that has focus *right now*, falling back to the space
that was active at quit. This works within one login session
(macOS window ids reset on logout/reboot; after that, windows
are re-tiled fresh). Crashes restore from the last autosave
(30 s interval) instead.

A restart of the Mac, or a logout, that begins while KiwiDesk is
running is the exception: KiwiDesk keeps the arrangement it had
when the restart began, and the first launch after it matches the
windows macOS reopens to it by app and title instead of by window
id. An app with one window goes back to its space at launch; the
others move into their spaces about 30 seconds later, once their
titles have settled — never the window you are working in, nor
one you moved since launch — and a window that reopens up to two minutes
after launch is still placed. An app's windows that share one
title go back to that app's spaces in no particular order. The
arrangement is used once, by that first launch. A plain Quit
counts the same way when the restart or login that follows it
begins within 10 minutes; later than that, the next launch starts
fresh: quitting lets the arrangement go.

A quit, restart or logout closes a dialog left open in KiwiDesk
as if you had pressed Cancel. If Settings is open with unsaved
edits, the quit stops and asks whether to save them, with
Settings in front: Save (Return) or Discard (⌘D) then quits, and
Cancel (Escape) keeps KiwiDesk running.
Closing the Settings window asks the same, and
Settings never keeps unsaved edits once its window is closed. A
logout, restart or shut down, and a SIGTERM — `kill`, launchd,
`kiwidesk service restart` — cannot wait for an answer and
discard them.

On quit, KiwiDesk moves each managed tiled window
back onto the screen its space is assigned to and arranges them
per `quit.layout` (see `quit.set_layout` below). KiwiDesk keeps
all managed windows on the single visible macOS Desktop (inactive
spaces are parked off-screen at the peek corner, not on a
different Desktop), so every reachable window lands there
together. Windows on a screen's background Desktops cannot be
repositioned without disabling SIP, which KiwiDesk never does —
the visible Desktop per screen is the arranged scope.

Floating windows are arranged too, on every space, shown or not;
a popup or other transient window is left alone. The next launch
puts each one back — in its space, still floating, at the frame
it had before the quit — a window you floated by hand included,
and one whose app reopens it late. A restart of the Mac or a
logout keeps them too, under the rules above. After a crash, a
window you floated by hand comes back without its float, so it
tiles again unless its space is in floating mode; only one that
had not reopened yet since the last quit keeps it.

Two restarts arrange nothing: an update's **Install and
Relaunch**, and `kiwidesk service restart` of a running service
whose new program is signed like the running one. Windows stay
where they are, hidden spaces' windows included, and the new
process picks them up in place — along with the session's
resized splits, weights and scroll positions and the windows you
floated or made sticky by hand; a quit and relaunch start the
sizing and the sticky windows fresh. Every other stop,
`service stop` and an automatic update included, arranges per
`quit.layout`. If the new process never
comes up, the windows stay as a crash leaves them, and the next
launch restores the arrangement.

### quit.set_layout

**Expects:** the string `"grid"`.

**Does:** picks how remaining managed windows are spread on quit.
`grid` builds a per-screen grid and round-robin fills it —
window 1 into cell 1, window 2 into cell 2, wrapping back to
cell 1 and stacking. Windows sharing a cell cascade vertically
like `overflow_all`, in **every** cell, so each title bar stays
reachable. After placing, KiwiDesk raises every window in a
fixed circle — cell 1 through the last cell, each pile top slot
first and deepest slot last — so within a pile every title bar
stays visible and later cells sit above earlier ones (one window
is exempt; see below). It waits for each raise to land before
issuing the next.

The whole restack is capped at one second across every screen.
The cap is a hard stop: once reached, the restack stops after at
most one more raise — it does not carry on through the rest of
the screen it was on, and it does not start a screen it had
not reached. Those windows keep whatever stacking the moves left
them in.

**The window you were last working in gets a slot chosen for
it** — the last one in its cell, so it sits in front of that
cell's pile — and is left out of the raise circle: no quiet
raise can lift another window above the frontmost app's key
window, so it is in front whatever the circle does. Every other
window lands where the circle puts it regardless of the z-order
at quit. If the frontmost app has no window in the grid, the
circle is followed exactly. KiwiDesk's own Settings window
tiles, so quitting with it frontmost places it last like any
other window.

A pile's windows also shrink so the cascade ends at its own
cell's bottom edge (floored at Floating's `min_window_size`),
keeping piles from spilling into the row below. Each screen sizes its own
grid from its window count `N` and the density target `T` (see
`quit.set_grid_target_depth` below), never past 4×4. One-shot
teardown placement: windows stay on their own screen, and
nothing is managed afterwards. Default: `grid`.

The setting is app-wide: it is stored in `gui.json` as
`quit.layout`, no profile carries it, and loading a profile never
changes it. It has no Settings row while `grid` is its one value.
The upgrade and a Lua-owned setup are as for
[`set_refusal_sound`](#set_refusal_sound), and the verb changes
the running value only, never `gui.json`.

The grid fills before it stacks. Up to six windows each take a
tile, split so the tiles come nearest square on that screen: on
16:9 one window fills it, two sit side by side, three share a
row, four take 2×2, five and six 3×2. When the last row is short,
its last window stretches across the rest — the window you were
last working in, since it is placed last. A portrait screen
mirrors this and fills column by column. Past six windows the
grid is the smallest step of the ladder 3×2 → 4×2 → 4×3 → 4×4
(mirrored on a portrait screen) whose cells hold every window
in piles `T` deep — at the standard 5: up to 30 windows 3×2, up
to 40 4×2, up to 60 4×3, beyond that 4×4. Windows pile only once
they outnumber its cells; until then each still takes a tile.

**Example:**

```lua
quit.set_layout("grid")
```

### quit.set_grid_target_depth

**Expects:** an integer between 1 and 20 (whole windows per cell).

**Does:** sets the quit grid's density target — the stack depth a
cell aims for before the grid grows. Grid dimensions stay
automatic, calculated per screen from that screen's window
count, and never pass 4×4; the target only moves the growth
thresholds. It is not a hard maximum: past 4×4, additional
windows keep cascading in its cells. Default: `5`.

The GUI twin is **General ▸ Windows per pile on quit**. The
setting is app-wide: it is stored in `gui.json` as
`quit.grid_target_depth`, no profile carries it, and loading a
profile never changes it. The upgrade, the verb's reach and a
Lua-owned setup are as for
[`set_refusal_sound`](#set_refusal_sound).

The thresholds sit on the ladder 3×2 → 4×2 → 4×3 → 4×4: 3×2
through `6×T` windows, 4×2 through `8×T`, 4×3 through `12×T`,
4×4 above. Up to six windows tile whatever the target.

**Example:**

```lua
quit.set_grid_target_depth(10)  -- denser piles, later growth
```

When the Accessibility permission is revoked mid-session, KiwiDesk
pauses window management and does not spread windows into the grid:
they stay where they are.
[Granting it again](user-guide.md#troubleshooting) resumes
management.

## Debugging

### debug_log

**Expects:** a string message.

**Does:** prints the message to the application log (viewable in
Console.app).

**Example:**

```lua
KiwiDesk.debug_log("hello from init.lua")
```

### get_state

**Expects:** nothing.

**Does:** returns a table with the current window and space state.
Fields: `active_space` (current space id or `nil`), `spaces` (array of
space objects), `windows` (array of window objects), `away_windows`
(array of the windows on Desktops no screen shows, each with `id`,
`app`, `bundle_id`, `space_id` — `nil` for a window found at boot
that no Space has filed yet — and `desktop`, its Mission Control
number, `nil` for a window on a full-screen Space), `monitor_count`,
`desktop` (the main screen's current Desktop — the number
bindings fire on), `exec_running` (count of `KiwiDesk.exec`
children still running).

`lineups` lists every lineup in definition order, each with
`name`, `icon` (`nil` for none), `screen_count`, `offered`
(whether it is for the connected screen count), `known_count`
(whether the live profile has a screen setup with that count;
true while no saved profile is live), `fully_shown`,
`partly_shown`, `cells` (each slot mapped to its Space), `focus`
(the slot that takes the focus, `nil` for none) and `cell_states`,
one per cell with its `slot`, its `space_id`,
`space_slot` (where that Space lays out now, `nil` for no
screen), `live` (whether the two agree) and `shown`. A
lineup is fully shown when it is offered, has a live cell, and
every live cell's Space is shown; `current_lineup` names the
[lineup shown now](#focus_lineup--focus_lineup_next--focus_lineup_previous--focus_lineup_last),
`nil` for none. It is partly shown when it is
offered and some, but not every, live cell's Space is shown.

:::unreleased
Each lineup also has `temporary`, true for one
[`new_lineup`](#new_lineup) made.
:::

Each space object has: `id`, `mode`, `windows` (array of window ids),
`focused` (focused window id or `nil`), `away_windows` (ids of the
space's windows that are on a Desktop no screen shows, in the order
they will return in), and — only while a stack
column carries an uneven `resize("y")` split — `stack_weights`
(window id → session weight, #67). Track spaces additionally
carry `track_breaks` (ids of the windows that start a track,
#128) and, while a track holds an uneven cross-axis split,
`track_weights` (head window id → session weight).

:::unreleased
A Scrolling space with shared columns carries `shared_columns`: one list
of window ids per shared column, in row order.
:::

Each space object also has `display`, the `list_monitors` id of
the screen it sits on, `nil` for a Space on no screen, and `shown`:
whether KiwiDesk shows it on that screen now. The active Space is
always `shown`, even with no screen, and a native full-screen Space
in front leaves `shown` true. On a screen that is not split, the
Space whose `shown` is true and whose `display` is D is the one
`list_monitors` names as D's `space_id`, so a bar can draw each screen's Spaces, empty ones
included, from these two queries. A bar re-reads them on
`space_change`, `desktop_change` and `monitor_change`.

On a screen [split into areas](#set_display_areas) each space
object also has `area`, the key of the area it sits in, as
`list_monitors` prints it in `areas[].key`; `null` on a screen that
is not split. Each area shows its own Space, so several Spaces with
one `display` can be `shown` at once; the one with a given `area`
is that area's `areas[].space_id` in `list_monitors`.

`display` is the `list_monitors` id, macOS's own number for the
screen, not the [screen number](#move_space_to_display) a screen
verb reads from a number; the two often look alike, so a `display`
of `1` passed to one names Screen 1 wherever the Space sits.
Each space object also has `fingerprint`, the `list_monitors`
fingerprint of its screen (`nil` for a Space on no screen), which
every screen verb takes as is. A verb that takes an area, such as
[`space_bar.set_edge`](#space_barset_edge), reads a fingerprint as
the screen's first area, so pass the Space's `area` first:

```lua
local state = KiwiDesk.get_state()
for _, space in ipairs(state.spaces) do
    if space.id == state.active_space then
        space_bar.set_edge("left", space.area or space.fingerprint)
    end
end
```

To name the screen instead, look `display` up in `list_monitors`:
the entry whose `id` equals it has the screen's `name`. Two
identical screens that macOS leaves unnumbered share one
fingerprint, and so share every setting stored by it
([twin screens](accepted-limitations.md),
[#734](https://github.com/KiwiCanopy/KiwiDesk/issues/734)).

A Stack space object also has `stack_position`: the side its stack
zone draws on the Desktop its screen shows now, a
[flip](#stacktoggle_stack_position) included.

Each window object has: `id`, `app`, `bundle_id`, `title`,
`floating` (boolean).

Each window object also has `pocket`: `"pocketed"` or `"out"` for
the [pocket](#pocket)'s window, `nil` for every other.

**Example:**

```lua
local state = KiwiDesk.get_state()
print(state.active_space)
print(state.desktop)

for _, window in ipairs(state.windows) do
    if window.floating then
        print("Floating: " .. window.app)
    end
end
```

### get_layout_info

**Expects:** nothing.

**Does:** returns the active Space's `space_id`, its layout in `mode`,
its `window_count` and the id of its `focused` window, `nil` where
none is. It fails where no Space is active.

**Example:**

```lua
print(KiwiDesk.get_layout_info().mode)
```

### explain_window

**Expects:** optionally a window id from `get_state`'s `windows`;
the focused window otherwise.

**Does:** returns why the window floats or tiles: `id`, `app`,
`bundle_id`, `space_id`, `mode`, `floating` (its own float flag,
as `get_state` has it), `float`, `app_rule`, `sticky` (`none`,
`global` or `display`), `fullscreen`, `presenting` and `focused`.
`float` holds `effective_float` (whether it floats: its own flag
or a floating-layout Space — for a sticky window, the Space it is
drawn on), `cause` (`detection`, `user`, `space_mode` or `nil`) and
`detection` (`reason` — `rule`, `panel`, `accessory_app` or
`fixed_size` — `is_guess`, and `escapes`, what would let it tile:
`make_tiled` or `app_rule.remove_float` for a rule,
`set_float_automatically` or `app_rule.set_tile` for a guess). A window
`make_tiled` tiled over its rule still reports the rule as
`detection`, with `cause` taken from its flag and Space. `app_rule`
holds the app's Space rule (`space`), its float rules
(`float_rules`), whether it has a Tile rule (`tile_rule`) and
`float_automatically`. `space_id`, `mode` and `app_rule` are `nil`
where the window has none. Any other id is refused, an away
window's included; ask `explain_app` instead.

`app_rule` also holds the app's titled Space rules
(`titled_app_rules`, rule → Space).

The answer also carries `title`, the window's title as `get_state`
has it.

`detection.reason` can also read `raised_layer`: a standard
window that floats because it opened above the normal window
level, such as a picture-in-picture video. Like `panel`, it has
no escapes.

### explain_app

**Expects:** an app's bundle identifier.

**Does:** returns what KiwiDesk knows of the app, for a window
`get_state` does not list: `bundle_id` (lowercased), `ignored`
(`by_rule`, an ignore rule; `built_in`, KiwiDesk's own ignore list; `built_in_raised`, whether
that list ignores the app's raised windows, as it does Ghostty's
quick terminal),
`running` (each process's `pid`, whether KiwiDesk `observed` it,
its `policy` and whether it is `hidden`), `windows` (the tracked
windows), `minimized`, `away` (each with its `space_id`) and
`app_rule`, as `explain_window` has it. An app nothing knows
answers empty lists.

Each entry of `windows`, `minimized` and `away` is the window's
`id` and `title`; a minimized or away window's title is the one it
had when it left, and a window found away at start has none
(`""`).

`explain_app` also takes a process name, and both commands return
`rule_key`, the name app rules know the app by: its bundle
identifier, or its process name where it has none, when
`bundle_id` is `null`.

### get_config_status

**Expects:** nothing.

**Does:** returns `{issues, sync}`: the Config Issues and the
sync folder's status. Each issue carries its `source` file, a
`kind` with its fields, and the `profile` where one applies:

- `profile_broken`, with a `cause`: `malformed_json`,
  `unexpected_shape`, `unreadable` or `newer_format`.
- `lua_vm_unavailable`.
- `lua_error`, with its `message`.
- `gui_config_unreadable`.
- `newer_format`: `source` is the file a newer KiwiDesk wrote.
- `unknown_call`, with its `name` and a `suggestion`, the verb
  it may have meant, or `nil`.
- `retired_call`, with its `name` and a `replacement`, the verb
  that replaces it, or `nil` where nothing does.
- `missing_font_family`, with its `name`.

- `lua_overridden`, with the `setting` `init.lua` set that the
  `source` file replaced at the config load.

- `kiwihub_key_taken`, with the `chord` and the `key`
  it was set for, because KiwiHub uses that chord itself.

A shortcut whose `symbol` is no SF Symbol is
`unknown_shortcut_symbol`, with its `layer`, `chord` and `symbol`.
A saved shortcut KiwiDesk could not install, so its key does
nothing, is `dead_shortcut`, with its `layer`, `chord` and a
`reason`: `lua_error` with the interpreter's `message`, or
`invalid_chord`.

`sync` carries the sync `folder` (`nil` when none) and a
`status`: `off`, `up_to_date`, `folder_unavailable`,
`changed_on_both`, `conflict_copy` with its `path`, or
`newer_on_another_mac` / `newer_here` with the `file` a newer
KiwiDesk wrote.

:::unreleased
`following` says whether this Mac keeps that folder in step; `folder`
stays named while it does not.

The reply also carries `window_previews`, whose `allowed` says whether
macOS lets the [Space overview](#space_overviewshow) show live previews
of windows.
:::

### get_settings

**Expects:** optionally a JSON Pointer, and optionally a Space id
after it.

**Does:** returns the live settings document, or the value the
pointer names in it. The pointers are the ids a change report
prints and [`keep_settings`](cli.md#raw-ipc-protocol) takes: the
live settings under `/settings`, keyed by the Lua names, and beside
them `/space_modes`, `/app_wide`, `/app_rules`, `/float_rules`,
`/tile_rules`, `/titled_app_rules`, `/float_automatically`,
`/focus_wrap`, `/mode_cycle`, `/space_history`, `/scroll_gesture` and
`/gesture`. Those are the values in effect; `/shared` holds what a
profile without its own follows, such as `/shared/focus_wrap`. An empty
pointer names the whole document; a pointer that names nothing, or a value that
is not a pointer, is refused.

:::unreleased
`/arrangement` holds the `fallback_space` where one is set, each lineup
under `lineups`, each Space's pin at the connected screen count under
`pins`, as a slot such as `2/1`, and `screen_order`, the screens in the
order `save_profile` stores. `list_monitors` answers the numbers in use
now, which can differ on screens no profile knows.
:::

Without a Space, a per-Space override is read at its own pointer
(`/settings/layout/stack/override/3/stack_position`), and a Space
with no override there is refused. With a Space, `/settings`
answers as that Space uses it: each override folded onto its
global value, the override maps empty or absent, and the Space
icons only that Space's. A size a resize moved is not a setting and
is not reported. An unknown Space is refused.

A call while the config loads can answer the previous load's
values or settings not yet applied; read from a binding or an
event instead.

**Example:**

```lua
KiwiDesk.bind("hyper+f", function()
  local side = KiwiDesk.get_settings(
    "/settings/layout/stack/stack_position", "2")
  stack.set_stack_position_override(
    "2", side == "left" and "right" or "left")
end)
```

### list_windows

**Expects:** optionally a Space id; every tracked window otherwise.
An unknown Space is refused.

**Does:** returns where each window sits, one entry per window, in
Space order: `id` (as `get_state` has it), `space_id`, `display`
(the `list_monitors` id of the screen it draws on), `shown`,
`frame` (`x`, `y`, `width`, `height`), `visibility`,
`effective_float` (as
[`explain_window`](#explain_window) has it), `focused` and
`fullscreen`. `visibility` is `visible`, `hidden`,
`partly` (another window covers part of it), or
`partly_left`, `_right`, `_top` or `_bottom` (the screen's edge cuts
it, and that side is still in view). A tile's frame is where its
layout places it; a float's is where KiwiDesk is moving it, else
its last reported frame. No app is asked. Frames are in screen
points from the top-left of the main screen, y growing down. A
window on a Space no screen shows, or parked out of sight, has
`frame` `null`, and `visibility` too where no screen shows it; a
full-screen window has no `visibility`.

`display` is the `list_monitors` id, not the
[screen number](#move_space_to_display) a screen verb reads from
a number. To hand a window's screen to one, pass the `fingerprint`
of its Space from [`get_state`](#get_state).

Each `list_windows` entry also carries `app`, `pid`, `index` (the
window's place in its Space's row, from 1; `null` for a window no
Space holds) and `z`: its stacking rank among the windows KiwiDesk
tracks on the screen `display` names, `0` frontmost, as macOS
reports it. A window no screen shows — on a Space no screen shows,
parked out of sight or minimized — has `z` `null`. The list's own
order is the Spaces' rows, not the stacking order: sort by `z` for
that. A window KiwiDesk does not track, such as a menu, counts
toward no rank, though it may cover a window.

Each entry also carries `title`, the window's title as `get_state`
has it, so a list reads without a second call. Titles need not be
unique; `id` names the window.

`z` and `visibility` can disagree. `visibility` follows the order
KiwiDesk arranged, as the App Bar does, while `z` is the order
macOS shows now: a tile an app raised over its pile by itself
reads `hidden` with `z` `0`. To work out how much of a window is
in view as macOS draws it, compare its `frame` with those of the
windows of lower `z` on its screen.

**Example:**

```lua
for _, w in ipairs(KiwiDesk.list_windows()) do
    if w.focused then
        print(w.frame.x, w.frame.y, w.frame.width, w.frame.height)
    end
end
```

### list_monitors

**Expects:** nothing.

**Does:** returns each connected screen's `id`, `name`, `fingerprint`
and `frame` (`x`, `y`, `width`, `height`), in the coordinates
[`list_windows`](#list_windows) uses, and `layout_frame`, the area
its shown Space lays windows out in.

It lists the screens as Screen 1 onwards, each with its number in
`screen` and `main: true` on the main screen.

It also reports `space_id`, the Space that screen shows (`null`
while it shows none) — on a screen that is not split, the Space
[`get_state`](#get_state) marks `shown` on that `display`.

On a screen [split into areas](#set_display_areas), `areas` lists
each area in reading order with its `key`, `name` (`null` for none
given), `x`, `y`, `w` and `h` in the screen's own points, and
`space_id`, the Space that area shows. The screen's own `space_id`
is always its first area's, `areas[0].space_id`, whichever area
has the focus, and `layout_frame` is that Space's. On a screen that
is not split, `areas` is empty.

Each area also carries `numbered_key`, `"N#id"`, the key a script
names it by.

And `slot`, `"C/N#id"`, the full key a
[lineup](#define_lineup--delete_lineup) cell names it by.

**Example:**

```lua
for _, screen in ipairs(KiwiDesk.list_monitors()) do
    print(screen.screen, screen.name, screen.space_id)
end
```

### version

**Expects:** nothing.

**Does:** returns the running `version` and `commit`.

**Example:**

```lua
print(KiwiDesk.version().version)
```

### help

**Expects:** nothing, or one command name.

**Does:** returns the API surface as a table. With no argument
you get every command grouped by its Lua table, each carrying its
arguments and a one-line summary:

```lua
{
  commands = <how many there are>,
  groups = {
    { name = "KiwiDesk", commands = { … } },
    { name = "app_bar",  commands = { … } },
    …
  }
}
```

Naming one command returns just its record — `name`,
`qualified_name`, `group`, `command`, `channel`, `summary`,
`aliases`, and an `arguments` list. An enum-valued argument also
carries `values` (its legal spellings) and `value_type` (the
Swift type they are read from).

An unknown name is an error carrying a did-you-mean suggestion.

`KiwiDesk.list_commands` is the same command under another name.
The terminal equivalents are `kiwidesk list_commands` and
`kiwidesk help <name>`, which render this for a human — see the
[CLI reference](cli.md#discovering-commands).

**Example:**

```lua
KiwiDesk.help()                     -- the whole surface
KiwiDesk.help("scroll.set_anchor")  -- one command
```

## Recipes

For integration recipes and advanced patterns, see the
[recipes](recipes/index.md).
