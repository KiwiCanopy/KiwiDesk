---
title: User Guide
description: The Settings app, profiles, and the
  visual editor — everything without touching Lua.
---

# User Guide: The Settings App

The Settings window explains its own rows: a label, often a
caption, and on some rows a `?` with a longer note. This guide
covers what those cannot say — how things interact, where a
setting lives, why a move was refused, and the files behind it.

Open Settings from the KiwiDesk menu in the menu bar, or press
**⌘,** while a KiwiDesk window is key.

**Shortcuts ▸ Built-in ▸ Show & hide** offers a rebindable
**Open Settings** row for a global key, under **KiwiDesk**.

That row ships on **`⌃⌥,`**, a [default
shortcut](#default-shortcuts), so Settings opens from anywhere.

The Settings window tiles into your layout like any other window
and answers the window shortcuts (float it with
`toggle_floating`, move it between spaces).

## Using Settings from the Keyboard

Out of the box, macOS lets **Tab reach text fields and lists
only**. Turn on **System Settings ▸ Keyboard ▸ Keyboard
navigation** and Tab reaches every control.

:::unreleased
Opening a page from the keyboard puts focus on the page, so the
next Tab reaches its first control; opening it with the mouse
takes no focus, as anywhere on macOS. **⌘K** puts the cursor in
the search field from anywhere in the window. In a window too
narrow for the sidebar, which then shows its pages as icons,
**⌘K** opens the search field in a popover.

With Keyboard navigation on, the sidebar is one Tab stop: **↑**
and **↓** open the page above
or below at once, stopping at the first and last, and focus stays
in the sidebar.
:::

The search field and **⌘K** belong to **Advanced**; the Simple
page has neither.

With keyboard navigation off, a control that cannot hold focus
hands it to the search field instead. VoiceOver is unaffected,
and every card and panel title is a heading for its rotor.

- A slider takes focus and the arrow keys step it, in the
  readout's own step.
- A segmented control is one Tab stop; ← / → move the choice.
- Where a row has right-click moves (rename, export or delete a
  palette; reorder spaces), press **⌃.** (**Control-Period**) on
  the focused row for the same menu.

## The Status Bar Quick Menu

**Show Spaces in KiwiHub** opens KiwiHub on its Spaces side
([`kiwihub.show`](lua-reference.md#kiwihubshow)) and shows that
side's shortcut beside it, unless that shortcut is a modifier tap,
a one-side chord or on ✦, which a menu cannot draw. The row stays
enabled while KiwiDesk is starting or until you press **Start
Tiling**.

A layout switched from the view picker, or from a Space's
right-click **Layout** menu, is **session-only**: it does not
rewrite the profile, and both say "not saved to profile" while
it drifts. **Keep in Profile** (`⌘S` in the view picker, and
the Layout menu's last row) writes what is on screen, every
screen at once, into the active profile — the layouts, not a
keyboard or mouse resize, which is session-only. A Settings Save does not touch a
temporary layout, which stays on screen through it, with two
exceptions: a Space whose layout you changed in **Settings →
Spaces** wins on Save, and saving `init.lua` in the Lua editor
reloads the config, which ends temporary layouts.

KiwiDesk checks for updates on its own in the background, and a
found update shows as a dot on the menu-bar icon and an
**Update Available…** row; nothing opens until you ask.

:::unreleased
The first time you click the icon after the dot reports a new
version, what's new opens right below it; after that, the menu's
row opens it.
**Download** loads the update, and you can close the popup
meanwhile: the menu's row shows how far it is. KiwiDesk restarts
only when you press **Install and Relaunch**. An update that is
ready to install also installs when you quit KiwiDesk, without
starting it again.

The quick menu has no check row of its own: ask for a check
from the foot of Settings ▸ General, which also says when
KiwiDesk last checked.
:::

**If you installed with Homebrew**, KiwiDesk keeps itself up to
date and `brew upgrade` steps aside; to move an older copy onto a
version that can do this, run `brew upgrade --cask kiwidesk`
once.

## How the App and init.lua Coexist

KiwiDesk keeps your custom Lua in `~/.config/KiwiDesk/init.lua`
and changes your file only when you save it in the Lua editor,
adopt it (below), or take one from a backup or from another Mac
through sync. Settings stores its own configuration in
`~/.config/KiwiDesk/gui.json` (global) and one JSON file per
saved profile.

- Custom Lua that is not app rules, float rules, tile rules,
  ignore rules, keybindings or profile bindings lives alongside
  the visual editor; a banner at the top of Settings points it
  out.
- If `init.lua` declares managed vocabulary (`app_rules`,
  `titled_app_rules`, `float_rules`, `tile_rules`,
  `ignore_rules`, `KiwiDesk.bind` and other keybinding
  definitions, `KiwiDesk.bind_profile_to_desktop`), Settings
  shows a raw Lua editor instead. **Adopt into Visual Editor…**
  imports them, comments the migrated settings out as a backup,
  and keeps your custom Lua (event hooks such as the sketchybar
  bridge) live where it can
  ([limitations](accepted-limitations.md)).

A `gesture.bind` or `gesture.unbind` line counts as a keybinding
here, and on the first launch below.

Once `gui.json` exists, the visual editor owns tiling, and
hand-written `set_gap_global` calls stop applying on screen
changes; persist custom tiling as a profile.

**First launch with an existing `init.lua`:** the default
`gui.json` is seeded as long as `init.lua` declares no managed
settings, so a file of event hooks boots GUI-managed. An
`init.lua` that sets tiling itself (`KiwiDesk.set_*`, rules, or
keybindings) gets no `gui.json`, and **Adopt into Visual
Editor…** is offered where it declares rules or keybindings.

A `kiwivision.define_lens` or `delete_lens` line counts as a
setting here.

## Start KiwiDesk

**Start at login** (**General**) reads and writes the real macOS
login item. Crash supervision is command-line only:
`kiwidesk service start` installs a helper that relaunches
KiwiDesk after a crash, never after a deliberate Quit ([CLI
reference](cli.md)). While that service runs, **Start at login**
shows as on and stops being editable; `kiwidesk service stop`
gives the checkbox back.

## Wake & Restart

Lua-only (`enable_wake_restore`, `set_wake_restore_delay` in the
[Lua reference](lua-reference.md)): after sleep or screen unlock,
KiwiDesk restores the arrangement captured when the Mac went to
rest (on by default, after a 1500 ms delay) and puts focus back
on the window you were in. A wake restore is skipped when the
screen setup changed during sleep; the screen-change profile
switch takes over.

:::unreleased
The windows also stay as they are when another profile is live than
when the Mac went to rest.
:::

If a restore leaves things wrong, **General ▸
Files & Reset ▸ Saved window arrangement ▸ Discard** clears it.

When KiwiDesk quits and opens again, it shows the Space you were
in, and a window opened while it was not running opens there too.

## Moving to Another Mac: Backups

**General ▸ Files & Reset ▸ KiwiDesk backup ▸ Export…** writes one
file with your settings, every profile, your saved palettes and
your Desktop bindings; **Restore from backup ▸ Restore…** puts it
back. Not included: the remembered window arrangement. For
continuous sync see [Keeping Several Macs in
Sync](#keeping-several-macs-in-sync).

A backup does not carry which Space each Desktop remembers
either: that stays on the Mac it was made on ([Spaces and
Desktops](spaces-and-desktops.md#every-desktop-keeps-its-own-space-and-its-own-windows)).

Restoring **replaces**, it does not merge, and what it replaces
goes to the **Trash**. On the way, the remembered window
arrangement on that Mac is forgotten, and KiwiDesk picks the
profile matching the screens connected *here* (a Desktop binding
still wins). Refused: a file that is not a KiwiDesk backup, one
from a **newer** KiwiDesk, one that would restore nothing, and
one carrying settings when this Mac's settings come from
`init.lua` (profiles and palettes alone restore there). A
restore that skips a profile or a palette says so.

`init.lua` travels only when asked, off by default: tick
**Include init.lua** when you export. The same backup is one
command away with `kiwidesk export_setup` and `kiwidesk
restore_setup` ([CLI](cli.md#commands)).

When you restore a backup that carries one, the confirm offers
the same **Include init.lua** checkbox, off each time: ticked, the
backup's `init.lua` replaces yours and runs at once. A Mac whose
settings come from `init.lua` restores settings only with the box
ticked.

Saved looks travel in a backup beside the palettes, and restore
wherever they do; **All settings ▸ Reset…** keeps them too. The
shared look travels with the settings, and each profile keeps
whether it uses it. Restoring a backup written before profiles
could share a look gives every profile its own, then the first
saved profile loaded lends the shared look to those wearing the
same one.

A look's wallpaper travels with it in a backup and through a synced
folder, and an older KiwiDesk refuses such a backup rather than
restoring the looks without their pictures.

The alert sound and the windows per pile on quit travel in a
backup. An older backup keeps them in its profiles instead, and
restoring it takes them from the profile that becomes active.

## The gui.json File

`~/.config/KiwiDesk/gui.json` holds the global base
configuration. On a fresh install it is created at first launch
with the [default shortcuts](#default-shortcuts); on a
hand-written configuration, the first time you Save in Settings.

### Keeping Several Macs in Sync

Pick a folder under Settings ›
General › Sync across Macs: iCloud Drive, or any folder Dropbox,
Syncthing, Nextcloud or a similar app keeps in step. With **Keep
in sync automatically** on, KiwiDesk copies `gui.json`, your
profiles, palettes, looks and `init.lua` into the folder as they
change, and applies what another Mac copies there. Your config
stays in `~/.config/KiwiDesk`; turning the switch off keeps it
there and leaves the folder as it is. Grant Accessibility on each
Mac; screen layouts, macOS Desktops and Desktop bindings stay with
each Mac.

A change from another Mac that lands while Settings holds unsaved
edits leaves your edits in place, and Save writes them on top. A
setting both Macs changed waits for Save, which lists each one in
a sheet where you pick Yours or Theirs; Save stays dimmed until
every row is picked, and `init.lua` edited on both is one row for
the whole file. When both Macs changed the configuration while
the folder could not be reached, nothing is copied until you
choose a side with Compare and Copy. KiwiDesk never reads a
conflict copy a sync app leaves beside the files (`gui 2.json`, a
"conflicted copy"); the sync status line names it. Reset All
Settings turns the switch off, so the folder keeps the
configuration the other Macs use; turning it back on, or restoring
a backup while it is on, asks which configuration to keep with
Compare and Copy.

The socket, the instance lock, the saved window arrangement,
`machine.json` and `bindings.json` (your Desktop bindings) live in
`~/Library/Application Support/KiwiDesk/` itself, so a synced
config folder carries neither file; Reset All Settings clears both.

### Older Versions and Migration Copies

When an update moves `gui.json`, a profile, your palettes or your
looks to a newer file format, KiwiDesk first keeps the file as it
was in `~/Library/Application Support/KiwiDesk/migration-backups/`,
under its own path with `.pre-v<format>` added; `<format>` is the
file's own format number, not a KiwiDesk version. One migration
copy is kept per file: the file before its latest migration. To go
back to an
older KiwiDesk, quit it, copy that file over the original and drop
the suffix. A file KiwiDesk cannot read at all — a hand edit that
broke the JSON, say — is replaced by the next save that writes it,
after the broken file is kept in the same folder with `.corrupt`
added, one copy per file. A backup does not carry the folder, and
Reset All Settings leaves it.

An older KiwiDesk never writes over `gui.json`, a profile, your
palettes or your looks once a newer one has saved them. It lists
the file under menu bar › Config Issues…, and a save that would
write it is refused until that Mac is updated. Versions before
3.0.0 do not have this check, so update every Mac sharing a synced
folder together.

### What gui.json Holds

```json
{
  "spaces": [ "1", "2", "mail" ],
  "app_rules": { "com.spotify.client": "music" },
  "float_rules": [ "com.apple.systempreferences" ],
  "ignore_rules": [ "eu.exelban.Stats" ],
  "profile_bindings": {
    "9C1F2A44-3B0E-4E7D-9A21-6D5C8B7E0143": {
      "profiles": [ "Developer" ], "desktop": 1
    }
  },
  "layers": [
    { "name": "default", "bindings": [...] }
  ]
}
```

- **`spaces`**: space ids (strings), in order.
- **`app_rules`**: app **bundle identifier** → space id.
- **`float_rules`**: bundle identifiers (optionally
  `bundle-id:title`) whose windows never tile.
- **`ignore_rules`**: bundle identifiers never tracked. No
  Settings control; Settings preserves it on save.
- **`profile_bindings`**: Desktop identifier → what that Desktop
  selects on your main screen. The key is the identifier
  KiwiDesk stamps into the Desktop itself, not its Mission
  Control number; the number sits in `desktop` as a label. On a
  Mac where the stamp cannot be written, the key is the number. A
  file in the older `{ "1": "Developer" }` shape is rewritten once
  on load. See [A binding follows its Desktop, not
  its number](spaces-and-desktops.md#a-binding-follows-its-desktop-not-its-number).
- **`layers`**: keybinding layers, only one active at a time.
  Each has a **`name`** ("default" for the main set), an optional
  **`icon`** (SF Symbol name or emoji), and **`bindings`**: rows
  of **`combo`** (e.g. `"cmd+alt+left"`), **`lua`** (the body
  inside `function() ... end`), **`kind`** ("navigation",
  "application", or "custom") and **`label`**.

An app with no bundle identifier, such as the Android Emulator's
`qemu-system-aarch64`, is named in these rules by its process name,
lowercased. An app that has a bundle identifier is named by it,
whatever its process is called.

A row may also carry **`desc`**, **`group`** and **`symbol`**,
written only when set ([Describing a
Shortcut](lua-reference.md#describing-a-shortcut)).

**`refusal`** holds `sound`, the alert sound when an action is
blocked, and **`quit`** holds `grid_target_depth`, the
windows per pile on quit, beside `layout`, how windows are
spread on quit. The first two are set on **General**; `layout`
is set from Lua (`quit.set_layout`).

**`look`** holds the shared look: every color, the bars' styling,
Liquid Glass, the focus border's shape and the global gaps, worn
by every profile without its own. Settings writes it; choose
whether each profile uses it in **Looks & Animations ▸ Look ▸
Shared look**.

A `profile_bindings` entry names its profiles as a list,
`profiles`, one per screen count, each for all screen setups — a
file with the older single `profile` is rewritten once on load —
and may also carry `screen`, the name of the screen its Desktop
was last seen on.

An item of `profiles` may instead be an object that binds its
profile for one screen setup, naming every screen by its
fingerprint as `list_monitors` prints it:
`{ "profile": "Studio", "setup": [ "Built-in Retina Display:1512x982", "LG UltraFine:2560x1440" ] }`.
A bare name binds for all screen setups.

A hand-edited `layers` list is normalized on load: empty names
are dropped, a duplicated name keeps its first entry, `default`
always exists and sits first, and an `icon` on `default` is
removed.

> This key was called `"modes"` in earlier pre-release builds. A
> file still using the old name loads as *no shortcuts at all*
> and the next Save writes that emptiness back, so run this
> **before** opening Settings:
>
> ```bash
> sed -i '' 's/"modes"/"layers"/' ~/.config/KiwiDesk/gui.json
> ```
>
> Repeat it for any file in `~/.config/KiwiDesk/profiles/` with a
> keybinding override, and rename `KiwiDesk.define_mode` and
> `switch_mode` in a hand-written `init.lua`. Or **Reset all
> settings…** trashes `gui.json` and reseeds the defaults.

To reset the app to what `init.lua` declares, delete `gui.json`.
Do not import one from an untrusted source: custom Lua in
keybindings runs on every reload.

## What Lives Where: Global vs Per-Profile

- **`gui.json` (global)**, shared by every profile: the base
  keyboard shortcuts, app rules, float rules, ignore rules, and
  Desktop → profile bindings.
- **Each profile's JSON**, applied only while that profile is
  active: which spaces exist and their order, layout mode, gaps
  and per-layout / per-space tuning, space-to-screen pins and the
  fallback space.

The alert sound when an action is blocked and the windows per
pile on quit are global too: they sit in `gui.json`, and loading
a profile never changes them.

The look is shared unless a profile keeps its own. The shared
look sits in `gui.json`; a profile with its own carries
`"look": "own"` and keeps it in its JSON. A new profile shares the
look if the profile it was saved from does. With a Lua-owned
`init.lua` there is no shared look.

The **Shared look** choice in Looks & Animations sets the profile you
are editing to **Shared** or **This profile only**, at once rather
than with **Save**, and only while nothing else is unsaved. A look
the switch replaces — the profile's own look, or the shared look
that **Make This the Shared Look** replaces — is gone unless it is
in **My looks**.

The animation switches are part of the look too: a profile using
the shared look takes its switches, and a look you save keeps them.
Applying a bundled look, or picking one in the tour, leaves your
animations as they are. When you first run this version, a profile
whose animations differ from the shared look's starts keeping its
own look, so nothing changes on screen.

How fast the animations play is the same in every profile and no
look carries it.

**Two hybrids.** Shortcuts and app rules are global, but a profile
can carry a sparse override of its own: shortcuts can add or
change specific bindings ([Shortcut Layers](#shortcut-layers)),
and app rules can pin an app to a different space or un-pin it
([Per-Profile Space Assignments](#per-profile-space-assignments)).
When profiles share a space name, one base rule is enough; when
their space sets are disjoint (Work `{1, 2, 3}` vs Home `{media,
games}`), give each profile its own override.

## Layout Defaults

The seven layouts are drawn side by side in the [Lua
reference](lua-reference.md#layouts--gaps).

### Per-Layout Tuning

What the fields' own notes do not say:

- **Stack** — the resize shortcuts are focus-aware: the split
  axis grows whichever zone holds the focus, the zone's own axis
  grows the focused window's share, and that share is
  session-only. A master zone lined up *along* the split axis has
  no reachable shares, which is the out-of-the-box case once the
  master count exceeds one; switch the orientation to vertical
  for individually resizable masters ([Accepted
  limitations](accepted-limitations.md)).
- **Scrolling** — its focus animation switch lives here, beside
  the layout rather than with the other animations.
- **Track** — the track shortcuts sit in Shortcuts ▸ Built-in ▸
  Move windows. Previous is the column to the left (or the row
  above), next the column to the right (or the row below),
  whichever way the axis runs.
  Track sizes and in-track shares are session-only.

Scrolling's duration has no row; it is
`animations.set_scroll_duration` in Lua.

The track shortcuts sit behind "Move windows in the track
layout", open from the start once you have a Track Space or a
track shortcut bound.

- **Floating** — switching a space to Floating with any window
  partly or fully off the screen (a scrolled-out column, a
  parked Monocle window) or piled behind another (a Monocle
  stack) arranges the space's windows in the grid KiwiDesk uses
  on quit; with everything already reachable, nothing moves.

That grid's windows per pile is set at **General ▸ Windows per
pile on quit**.

> **A few resize behaviors are accepted limitations, not bugs** —
> the inner window of a nested BSP pair not growing, or the shares
> of masters lined up along the split not moving. See
> [Accepted limitations](accepted-limitations.md).

### Per-Space Overrides

A space's override editor (from its row in Spaces) edits the layout the space currently uses. Each row's
**Override** checkbox, unchecked, inherits the Layout Defaults
value; checked, the control appears seeded with the current
value. A field greyed by a switch on another page (Grid's
auto-size, Track's auto limit) says so and links Layout
Defaults.

Every space row carries a **Customize** button; its badge counts
that space's overrides, dimmed while a Floating space keeps them
for when it tiles again. The row's right-click menu
has it too.

:::unreleased
The editor opens under the row; Escape closes it.
:::

Changing a space's layout never deletes overrides; each layout
keeps its own, and **Saved for _N_ other layouts** at the foot
lists them. **Reset All Layout Overrides** there clears
every layout's, after a confirmation.

## Screens

Drag a space chip onto a screen to pin it there. Every chip is
also a menu, which is the keyboard route ([Using Settings from
the Keyboard](#using-settings-from-the-keyboard)).

A space with no pin follows the main screen, moving with
whichever screen is main when you dock and undock. Its chip is
outlined and sits in the **Follows main screen** strip at the top
of the main screen's card; a pinned chip is filled. Drag a chip
onto the strip, or pick **Follows main screen** in its menu, to
unpin it. With one screen there is no strip.

KiwiDesk recognises a screen by name and resolution; two of the
same model are told apart as [Accepted
limitations](accepted-limitations.md) describes. A space pinned to an
absent screen gets its own card below the picture with **Follow
the main screen**.

With more than one screen, keep clear the bottom corner KiwiDesk
parks each one's hidden windows in, or they show on its neighbour
([With more than one
screen](spaces-and-desktops.md#with-more-than-one-screen)).

The **focused screen** is the one you last clicked — a window or
the bare wallpaper. A new window, and a global sticky window,
appear on that screen's space. Clicking the menu bar or the Dock
does not move focus.

Opening an app whose [app rule](#app-rules) names a space on
another screen moves the focus there with its window.

A new window of a running app follows its app rule the same way.

## Gaps & Borders

### Shared by all borders

**Width** and **Corners** at the top set the focus border; the
drag markers take the corners too. With unfocused borders on, keep
inner gaps at least twice the width so two neighbouring borders do
not touch.

### Focus Border

The border's colours are in **Looks & Animations ▸ Colors &
glass**: the focused one
under **Accent**, the unfocused one under **Window marks**, each
dimmed while the matching switch here is off.

**What gets no border.** Launcher and panel overlays (Spotlight,
Raycast, Alfred): never managed, never in a bar. Windows in
native (green-button) fullscreen: macOS moves such a window off
the Desktop, so the bars hide there, no layout pass or focus
raise targets it, and its space tiles as if it were away; it
keeps its slot and tiles back when it leaves fullscreen.

**The pills.** Focusing or swapping toward an edge with no window
there bounces the border; the window never moves.

With Wrap around set to This screen or All screens, focus and
swap go round instead; the border bounces only where there is
nowhere to go — with Wrap around Off, or across a Scrolling or
Monocle row.

A refused resize bounces and shows a frosted pill:

- *Minimum window size reached* — the window can shrink no
  further than the configured minimum.
- *Neighboring window at its minimum size* — growing stopped
  where a neighbour would drop below its minimum; the neighbour
  marks itself.

  It also shows once, without a press, when a window arriving in
  a split cannot fit beside a neighbour already at its minimum.

- On a scrolling space, growing stops at a maximum the app
  enforces (System Settings will not grow past its own width).

Where the split or the weight reaches its own limit before any
window does, the pill says *Largest share reached* or *Smallest
share reached*.

Where windows that do not fit wait behind a `+n` overflow mark, a
grow along that line does not stop at the neighbour: the neighbour
joins the windows waiting and the `+n` counts it. Shrinking a window
alone on that line brings the next one back.

Where the limit is the **app's own** — a minimum or maximum the
app enforces, which KiwiDesk learns — the pill says so instead:
*This app won't go smaller*, *Neighboring app won't go smaller*,
*This app won't go bigger*. Lowering the configured minimum does
not move those.

The two neighbour pills name the neighbour's app, since that window
may be out of sight behind an overflow mark: *Neighboring Safari
window is at the minimum window size*, *Neighboring Safari window
won't go smaller*.

Running out of screen is a silent stop.

A held resize shortcut also stops silently at a limit. A fresh press
there shows the pill.

Floating windows join directional focus as a second tier: when
no tiled window lies in the pressed direction, focus reaches a
floating window that way.

### Drag Visuals

Releasing a dragged window over another's slot on the same
screen swaps the two. Dragging onto another screen moves it
there, live: once the cursor settles on the other screen, its
windows slide apart to open a slot, and pulling the cursor back
moves the window home. Releasing outside every slot on your own
screen snaps the window back. Floating windows show no overlay
and cannot be dropped onto a tiled slot; use *make tiled* first
([Accepted limitations](accepted-limitations.md)).

On a screen split into areas, dragging into another area moves
the window there live too, the same way.

A floating window dropped on another screen moves into the Space
that screen shows, and stays where you let go of it, clear of
the bars. A sticky window keeps its own Space.

A floating window keeps the size and place you give it. Only a bar
on the top edge moves one: down, at the same size, until its title
bar shows. A bar on the bottom or a side never moves it.

### Sticky Windows

A **sticky** window stays visible on every space. Two scopes
(stickiness is per window; there is no app-rule list):

- **Toggle sticky everywhere** — every space of every screen
  (pushpin mark).
- **Toggle sticky on this screen** — every space of its home
  screen, the one its home space is on (pushpin mark with a small
  screen). Moving it to a space on another screen re-homes it
  there.

**Toggle sticky everywhere** is a shortcut under Size & float.

**Toggle sticky on this screen** has no default key and no row
there; bind
[`toggle_display_sticky`](lua-reference.md#toggle_display_sticky)
in the Lua bindings drawer.

Moving a global sticky window anywhere, or a screen-sticky window
to another space on the same screen, is refused with a brief pill. On a single
screen the two are identical. The flag survives closing and
reopening the window and is independent of floating: a floating
sticky window keeps its frame everywhere; a tiled one tiles into
every space's layout near where it sits on its home space, keeps
a fully visible slot on a crowded space, and can be reordered or
mouse-resized only on its home space — elsewhere the gesture
snaps back and the mark expands into a pill naming the home
space. The same pill appears when you drag another window onto
its slot.

:::unreleased
Sticky windows stay on their **macOS Desktop** when you switch to
another. Lua can bring them along, where macOS lets KiwiDesk move
windows between Desktops
([`sticky.set_desktop_reach`](lua-reference.md#stickyset_desktop_reach)).
:::

A global sticky window follows the space you focus onto its screen; when
that space is a floating-mode space on another screen, KiwiDesk
moves the window there at its last size, scaled to the screen.

The refusal pills ride the sticky **mark**: with **Show mark on
sticky windows** off, a refused move fails silently. The Space
Bar's badge shows *which* windows are sticky either way. (Lua:
`sticky.set_mark`, `space_bar.set_sticky_badge`,
[`sticky.set_color`](lua-reference.md#stickyset_color),
[`floating.set_color`](lua-reference.md#floatingset_color).)

## Bars & Pocket

**Thickness** runs 20–80 pt on the **KiwiShelf** card; Lua
([`kiwishelf.set_thickness`](lua-reference.md#kiwishelfset_thickness))
takes any value from 20 up.

### App Bar

The App Bar renders only in **Monocle** and **Scrolling**, and
its card has no on/off row.

Its visibility is **Show in Monocle** and **Show in Scrolling**
under the App Bar in **Each bar and Pocket**.

Drag an item to reorder the windows.

Click a grouped item to list its windows; a row picks one.

Styling it differently per layout is
Lua-only: an `app_bar.*` field has a `monocle.set_app_bar_*` /
`scroll.set_app_bar_*` twin ([Per-layout App Bar
overrides](lua-reference.md#per-layout-app-bar-overrides)),
except the App Bar's edge, which every layout shares.

Whether the App Bar reserves its strip is global too
([`app_bar.set_reserve`](lua-reference.md#app_barset_reserve)).

The starter setup puts the App Bar on the bottom edge and
the Space Bar on top; set both to one edge to share one shelf.

Floating windows come last, past a thin line and the floating
symbol. They cannot be dragged; **Tile Window** on the item's
right-click menu tiles one.

**Liquid Glass** is one switch for both bars, the shortcuts
panel, the drag ghost, and the sticky mark
(its own card in Settings); on macOS before 26 each draws its
flat look instead, the ghost a blur.

It covers the floating mark too.

It covers the plates a Space switch slides too, and the Space,
Desktop and layout plates.

On by default, on every surface. While macOS's **Reduce
transparency** (System Settings ▸ Accessibility ▸ Display) is on,
each surface draws its look without glass — the bars their Boxed
or Plain shape with the Fill fully opaque, and no plate for a
fully transparent Fill — and the switch stays as you set it.

### Space Bar

One bar per screen, listing that screen's Spaces in profile
order. Click a Space to switch to it.

Click an app glyph to switch to its Space and focus that window.

Resting the pointer on a one-window glyph, or on an App Bar item
that cuts its title, shows that window's name beside the bar.

A glyph with a count badge, a `+n` badge and an App Bar group of
two or more windows are lists: click one to open its list beside
the bar, then click a row to switch to that window. The click on
the item switches nothing. A check marks the window that has the
focus.

An open list stays until you pick a row, click its item again,
press Escape or click elsewhere. The arrow keys walk its rows and
Return picks one.

A Space shown as its window count lists its windows when you rest
the pointer on it, since clicking it switches to that Space.

A list too long for the screen ends in **More windows**, which
opens a menu of every window. With VoiceOver, pressing the glyph
opens that menu.

A Space holding more apps than fit keeps its focused app in the
middle, with a `+n` on each side for the rest — at either end of
the row one more glyph fits instead.

A `+n` always stands for two glyphs or more: where only one would
be hidden, that glyph shows in its place.

While your pointer rests on
a Space it holds still, so a second click lands where the first
did; it re-centres once the pointer leaves. With **Windows in
other Spaces** set to *Window count*, a Space not on screen draws
no glyphs, so a click anywhere on it switches.

While a shortcut layer other than `default` is active, its icon
— or two letters of its name when it has none — leads the bar,
ahead of the Spaces ([Shortcut Layers](#shortcut-layers)).

The menu bar icon can show the Space each screen is showing — its
icon, or its name where it has none — with the active layer's icon
ahead of them.

What the menu bar icon shows is Settings ▸ Bars & Pocket ▸ KiwiShelf ▸
When a bar is out of view ▸ **Menu bar icon**; at its default, Auto,
it stands in for the Space Bar wherever a screen shows none at rest.

The bar shows the Desktop you are looking at: a window on a macOS
Desktop you are not looking at is not listed, and *Hide empty
Spaces* hides a Space holding only those. *Open or Focus* still
reaches such a window and switches Desktops to it.

A sticky window's glyph is listed under one Space only, the one
it *renders* on: a global sticky window under the Space you are
focused on, a screen-sticky window under the current Space of its
own screen.

| Mark | Where it sits | Means |
| --- | --- | --- |
| Global sticky mark | On the window, top-right corner | **Global sticky** — every Space of every screen |
| Screen sticky mark | On the window, top-right corner | **Screen sticky** — every Space of its home screen |
| Floating mark | On the window, top-right corner — left of a sticky mark | A **floating** window |
| Badge, glyph's **top-left** | Space Bar | That window (or one in the group) is **sticky** |
| Badge, glyph's **bottom-left** | Space Bar | That window is **floating** |
| `+n` / count badge, glyph's **top-right** | Space Bar | How many windows a grouped glyph holds |

A window that floats only because its Space is in Floating
layout wears no floating mark. Glyphs wearing the floating badge
come last in their Space's row. The badges have no Settings
toggle; Lua hides them with `space_bar.set_sticky_badge(false)`.

A window out of the [pocket](lua-reference.md#pocket) wears the
**pocket mark** inside its top-right corner, in place of its
sticky and floating marks, and its glyph wears the **pocket badge**
on the bottom-right, beside the floating badge; that glyph comes
last in its row too.

**Drag a window onto a Space** to move it there:

- **Flick and drop** — release before the ring fills; the window
  jumps there and you stay.
- **Hold to place** — pause for the **Spring delay**; the view
  springs to that Space with the window in its live layout, so
  you can drop it exactly where you want. Move the cursor off
  the item before the ring completes to cancel. Under **Reduce
  Motion** the ring does not sweep: it stays away for the first
  half-second, then appears whole for the rest of the hold.

Dropping onto the Space a window is already on does nothing.

While dragging, hold over a bar's faded end to autoscroll a bar
that overflows.

## Profiles

### One Profile on Every Screen Setup

A profile works on any number of screens: one list of Spaces, and
an [arrangement](spaces-and-desktops.md#one-profile-every-screen-count)
for each screen count, so plugging a screen in or unplugging one
needs no second profile.

The **New Screen Setup** window opens when the connected screens
are a setup no profile holds, plugging in or unplugging alike, and
this Mac has no [default](#which-profile-loads) for that many
screens. Its picture shows the profile's own arrangement for that
many screens, else the [suggested
arrangement](spaces-and-desktops.md#one-profile-every-screen-count).
With more than one screen, move Spaces and renumber screens there
before you answer.

Under **Use** and **Later**, you move Spaces only while the
profile has no arrangement for this many screens; once it has
one, they keep it and only the screen numbers change. **Copy…**
always lets you move them, and **Later** sets those moves aside.

The **Profile** menu lists every profile. It preselects the one you
last used here with that many screens, else the one running now,
else the Standard Spaces. Picking another profile drops your edits
and shows that profile's own suggestion.

- **Use** adds these screens and the arrangement shown to the
  profile, so they load it from then on without asking.
- **Copy…** makes a new profile that starts as the picked one, with
  the arrangement shown.
- **New profile from Standard…** makes a new profile from the
  Standard Spaces, laid out for these screens; it is the only
  choice while the Standard Spaces are picked.
- **Later** runs what the window shows and saves nothing, until you
  load a profile or Save. The window asks again the next time these
  screens connect.

When a Desktop binding loads a profile on screens no profile holds,
the window opens even with a default set, and offers only **Use**
and **Later**.

**Always use ‹profile› for N screens** makes the profile this Mac's
default for that many screens: any setup of that count no profile
holds then loads it without the window, arranged as suggested.
**Use** alone sets no default. Settings ▸ Screens ▸ **New screens**
changes the default for the connected count, and **Ask each time**
brings the window back.

While the [starter setup](#your-first-run) is your only profile,
nothing asks, and the window starts with the first profile you
save. A config `init.lua` manages never gets the window.

Change where each Space goes later on Settings ▸
[Screens](#screens), then **Save**. Profiles ▸ **Known screen
setups** forgets one combination of screens; forgetting a profile's
last setup of a screen count forgets that count's arrangement too,
unless it is the only count the profile knows.

### Which Profile Loads

The card at the top of the Profiles page answers for your
machine now — *"Right now: 2 screens →
Desk (it holds this screen setup)"* — naming which rung resolved
it; its **?** lists the rungs.

While no profile of yours holds the connected screens and the
starter setup runs, the card names **the Starter**. A profile
running on screens it has no arrangement for reads as a suggested
arrangement until one is kept ([One profile, every screen
count](spaces-and-desktops.md#one-profile-every-screen-count)).

The rungs, in order:

1. A **Desktop binding** on the Desktop your main screen is on
   ([macOS Desktops](#macos-desktops-mission-control)), when
   a profile is bound there for this many screens. With none
   the binding stands aside and the rungs below decide.
2. An **exact screen match** — these exact screens. It stops
   matching the moment you swap one out, unless you saved a set
   for the new hardware too.
3. The **default for this screen count**, whatever screens are
   plugged in.

   The default is this Mac's own: **make default** sets it, and
   saving a profile never does. When it loads after you connect
   screens, it saves them under it if it has been saved for that
   many screens; otherwise it arranges its Spaces as suggested and
   saves nothing.
4. With no default, a **built-in Standard** for that screen
   count, or a line saying nothing matches.

   With no default, the **New Screen Setup** window asks which
   profile these screens use ([One Profile on Every Screen
   Setup](#one-profile-on-every-screen-setup)). Until you answer,
   the profile you last used here with that many screens runs,
   else the profile running now, else the Standard Spaces.

A profile saved for two *different* screens sorts after your
exact matches but before one-screen profiles.

### The Profile Banner

The dropdown at the top of any section picks what your edits
target. Each profile is listed once: on top what is on screen —
the loaded profile, or the Standard or temporary layout in its
place — then every other profile, under a **For N screens**
heading per screen count when there is more than one.

A profile that knows several screen counts is listed under each.

- **The top row**: saving adopts your changes into the loaded
  profile.
- **Another profile, without switching**: Save writes to that
  profile's JSON. Each App Rule and shortcut says which profiles
  it applies to.

:::unreleased
While you edit another profile, the sidebar leaves out the pages
no profile owns: KiwiHub, KiwiVision, AI, General and Mac Checklist.
:::

Saving a profile that isn't loaded leaves the running layout
alone until it next loads, except for an App Rule or shortcut it
shares with the loaded profile ([Per-Profile Space
Assignments](#per-profile-space-assignments)). **Save a copy…**
while editing a stored profile duplicates it with your pending
edits, without touching the running layout.

The shared look is the other exception: saving a profile that
uses it changes it at once wherever it is worn, the running
layout included. A copy of such a profile whose look you changed
keeps that look as its own.

### Saving

**Save** writes to the current target and adds or refreshes the
connected screen setup.

Save works at any screen count: on screens the profile has not
been saved for, it adds them and the arrangement shown.

A screen setup the profile has no set for is itself an unsaved
change, listed as a **Screens** row. On a temporary layout or a
built-in Standard the slot reads **Save as New Profile…**.

Loading a profile saved for this many screens moves the connected
screen setup to it from any other profile, so the next time these
screens connect, it loads. Saving adds the connected screen setup
only when no other profile has it.

While management is **paused** (Accessibility off), KiwiDesk
detects no screens, so any save that captures the live screen
setup is unavailable. Shortcuts, app rules, float and ignore rules,
the space list and Desktop bindings carry no screen setup, so
**Save** still writes `gui.json` for them and keeps counting the
layout edits until you grant access.

The same holds before you press **Start Tiling** for the first
time: until then KiwiDesk detects no screens either.

Neither live save carries a keybinding override: to give a
profile its own shortcuts, pick it in the banner while it isn't
loaded and edit its Shortcuts page.

### Built-in Standards & Presets

One workflow layout per screen count is the *Standard* that
resolves silently when no saved profile matches; the starter
setup is derived from the screens you have ([Your first
run](#your-first-run)) and is offered for that count alone. Where
a preset does not name a layout for a space, the space takes the
layout its screen suits. Applying a preset saves it as a real,
editable profile; presets cannot be deleted.

**Your profiles** lists the profiles you saved. The starter setup
is the one **Starter** row in the **Built-in** card below it.

Presets are picked on the setup tour's Spaces step, under **Start
with**; Profiles does not list them. Developer is the Standard at
every screen count. Over Spaces you changed, a preset replaces
only your Spaces and their layouts, and the step's **Revert** puts
them back while the tour is open.

## App Rules

**The title match is case-sensitive**, and "Info" also catches
"Information"; the live window list under the chips shows what
the rule as written would float. Dialogs, sheets and
picture-in-picture windows float whatever a rule says, as do
windows of apps that remain accessory processes. For an app you
have not installed, `app_rules` in Lua takes bundle identifiers
([Finding a bundle
identifier](lua-reference.md#finding-a-bundle-identifier)).

Apps with **macOS native tabs** (Finder, Terminal, Ghostty) are
one tile per window that follows the active tab. Tabs cannot be
split into separate tiles.

### Ignore Rules (Lua only)

An ignore rule makes KiwiDesk treat every window of an app as
nonexistent — no space assignment, no window events — for HUDs,
menu-bar utilities, and apps that misbehave when AX-tracked.
There is no Settings control: add bundle ids to `ignore_rules =
{ ... }` in `init.lua`, or to the root `ignore_rules` array in
`gui.json` ([ignore_rules](lua-reference.md#ignore_rules)). An
ignore rule also opts a misbehaving tabbed app out.

### Per-Profile Space Assignments

An App Rules row's **Applies to** picks the profiles its rule
reaches: **All profiles** keeps the rule in `gui.json`, and
otherwise each ticked profile stores it in its own JSON. A new
value reaches only the ticked profiles; the others keep theirs,
and the trash removes a rule.
Removing a shared rule from one profile stores a `null` there.

A profile stores a sparse diff: `app_rules` maps apps to spaces,
while `float_rules` and `ignore_rules` are objects whose `true`
entries add rules and `null` entries remove inherited ones:

```json
{
  "app_rules": { "com.apple.mail": null },
  "float_rules": {
    "com.apple.systempreferences": null,
    "com.apple.finder:Get Info": true
  },
  "ignore_rules": {
    "eu.exelban.Stats": true,
    "com.example.inherited": null
  }
}
```

An absent entry inherits. Effective Ignore applies last as the
hard gate. Ignore has no GUI control; Settings preserves the
hidden object across saves, copies and renames.

## Shortcuts

Every shortcut lives in a **layer**; only the active layer's
bindings fire. ("Layer", not "mode": *mode* names a space's
layout.)

> **Upgrading and every shortcut is gone?** See [The gui.json
> File](#what-guijson-holds) for the `"modes"` → `"layers"` fix,
> before opening Settings.

### Your first run

A fresh install seeds a setup chosen for the screens you have.
**Every screen opens in scrolling**, except the smallest, which
opens in monocle.

The slot is 85% of the screen; on an ultrawide or super
ultrawide it is 30%.

| Your screen | Gets, best first |
| --- | --- |
| Laptop (under 1900 pt wide) | scrolling · monocle |
| 2K / 4K desktop (1900–3000 pt) | grid · stack · bsp · scrolling |
| Ultrawide (3000 pt +, or 2.1:1 up to 3:1) | stack · track · grid |
| Super ultrawide (3:1 and wider, e.g. 32:9) | stack · track · grid |
| Portrait (taller than wide) | stack · grid · monocle |

Screens are measured in points, so a 5K 27" and a 1440p 27" get
the same answer. "Smallest" is read from width alone, so a 27"
beside an ultrawide opens in monocle.

The total is 3 spaces for one screen and 5 for two, three or
four, then one more per screen up to ten. Below four screens each
screen's share is proportional to its width; from four to nine,
the widest screen holds its first space and the floating one, and
every other screen one space; from ten, every screen holds one.
Away from an ultrawide, every setup with room for it gets exactly
one floating space, on the widest screen.

Only a screen holding two or more spaces opens as above. A screen
holding one opens in the first layout of its list here that no
other screen holds, or the one fewest screens hold once all are
taken: laptop monocle · scrolling, desktop grid · stack · bsp ·
scrolling, ultrawide stack · track · grid, portrait stack · grid ·
monocle.

Each layout is tuned for the screen it sits on, scrolling for
the widest screen that opens in it, and the minimum window size
follows the main screen — larger on an ultrawide or super
ultrawide main. A stack gets two mains side by side
on an ultrawide and three on a super ultrawide; on a portrait
screen its stack runs along the bottom. Scrolling on an
ultrawide or super ultrawide centres the focused window and
keeps a lone window at its slot size, and each scrolling space
scrolls the way its own screen faces — vertically on a portrait
screen.

With an ultrawide beside other screens, scrolling lives on the
ultrawide alone: every other screen holding two or more spaces
opens in monocle and ends in its own floating space, so a laptop
beside an ultrawide gets monocle · floating, and the ultrawide
scrolling · stack · floating. A screen holding one space takes its
list above, monocle in place of scrolling. From four screens the
widest ultrawide holds the two spaces and the only floating one.

While you are still on the starter setup, connecting or removing
a screen re-derives it and the `⌃⌥N` space shortcuts extend to
new spaces (up to ten).

It is saved as a profile named after your main screen —
**Ultrawide**, say, or **Widescreen + 1** across two screens —
and the same setup is always available as a preset of that name.

No save writes it: while it is loaded, Save reads **Save as New
Profile…** and keeps your changes as a profile of your own. A
one-click change still lands in it: **Keep in Profile**, Settings'
**Keep** and **Keep All**, adding or removing a Space, **Glyphs per
Space**, the shelf's paint, a wallpaper and the setup tour.
A change only to what `gui.json` holds — the settings
[Saving](#saving) lists as saved while management is paused —
reads **Save** and writes `gui.json` alone.

The tour offers the same setup as **Suggested** under **Start
with** on the Spaces step, in place of a preset of that name.

### Default Shortcuts

| Action | Shortcut |
| --- | --- |
| Focus window left / down / up / right | `⌃⌥←` `⌃⌥↓` `⌃⌥↑` `⌃⌥→` |
| Go to space | `⌃⌥1` … `⌃⌥9`, then `⌃⌥0` for the tenth |
| Go to previous / next space | `⌃⌥⌘←` / `⌃⌥⌘→` |
| Go back / forward in space history | `⌥⌘Tab` / `⌥⌘⇧Tab` |
| Move to space | `⌃⌥⇧1` … `⌃⌥⇧9`, `⌃⌥⇧0` |
| Swap with window left / down / up / right | `⌃⌥⇧←` `⌃⌥⇧↓` `⌃⌥⇧↑` `⌃⌥⇧→` |
| Move to space and follow | `⌃⌥⌘1` … `⌃⌥⌘9`, `⌃⌥⌘0` |
| Grow / Shrink width | `⌥⌘2` / `⌥⌘1` |
| Grow / Shrink height | `⌥⌘5` / `⌥⌘4` |
| Toggle floating | `⌃⌥F` |
| Toggle sticky everywhere | `⌃⌥S` |
| Toggle KiwiVision | `⌃⌥V` |
| Show look picker | `⌃⌥⇧L` |
| Next / previous layout | `⌃⌥C` / `⌃⌥⇧C` |
| Reset the space's sizes | `⌃⌥R` |
| Maximize the window | `⌃⌥M` |
| Pocket this window | `⌃⌥P` |
| Show / hide Space Bar, App Bar | `⌃⌥G`, `⌃⌥H` |
| Window switcher / view picker | `⌃⌥J` / `⌃⌥L` |
| Show shortcuts panel | `⌃⌥K` |

**Open Settings** ships on `⌃⌥,` as well.

:::unreleased
`⌃⌥0` goes through your
[temporary Spaces](spaces-and-desktops.md)
([`focus_space_temporary`](lua-reference.md#focus_space_temporary)). In
a new setup no space has a `0` key, so the tenth has none; a setup from
before, where `0` belongs to a tenth space, keeps it.

`⌃⌥⌘↑` opens the
[Space overview](lua-reference.md#space_overviewshow), and closes it
again.
:::

`⌃⌥Z` takes back the last change to the space's arrangement and
`⌃⌥⇧Z` makes it again
([`undo_layout`](lua-reference.md#undo_layout)).

`⌃⌥` moves your focus, `⇧` acts on the window — swaps it or
sends it to a space — and `⌘` steps through the spaces or sends
the window and follows. Resizing has its own layer, `⌥⌘`, which
also carries the space history on `Tab`, `⇧` stepping it the
other way as it does everywhere on macOS. A space past the tenth,
or one with a name, has no digit: the space steps and the history
reach it, and Shortcuts can give it a key of its own.

`⌃⌥C` moves the focused space to its next layout
([`cycle_mode`](lua-reference.md#cycle_mode)) and `⌃⌥⇧C` to the
previous one, `⇧` stepping back as it does on `Tab`. `⌃⌥J`, `⌃⌥K`
and `⌃⌥L` open **KiwiHub**
([`kiwihub.show`](lua-reference.md#kiwihubshow)), one panel whose
sides are listed together under Shortcuts ▸ Built-in ▸ Show & hide ▸
KiwiHub:
`⌃⌥J` the **window switcher**, `⌃⌥K` the **shortcuts panel**, where
typing searches your shortcuts, and `⌃⌥L` the **view picker**,
which switches the layout of the space under the pointer, the
profile and KiwiVision. `Tab` and `⇧Tab` step through its sides.

`⌥⇥` opens the window switcher on the app of the window you used
last, that window selected
([`kiwihub.show_last_app`](lua-reference.md#kiwihubshow_last_app)).

Letting go of `⌥` switches to the selected window, and a quick press
switches without showing KiwiHub.

`⌃⌥O` opens KiwiHub's **Spaces** side, and closes it again.
While KiwiHub has the keyboard, only a modifier tap set to one of
its sides works, as that side's shortcut does; while another
KiwiDesk panel has it, no modifier tap does.

`⌃⌥⇧L` opens the **look picker** over the focused screen, and
closes it again
([`look.show_picker`](lua-reference.md#lookshow_picker)), listed
under Shortcuts ▸ Built-in ▸ Show & hide ▸ KiwiDesk.

`⌃⌥R` returns the focused space's sizes to what your profile set
([`reset_layout_sizing`](lua-reference.md#reset_layout_sizing)),
listed under Shortcuts ▸ Built-in ▸ Size & float.

`⌃⌥G` shows or hides the Space Bar and `⌃⌥H` the App Bar
([`space_bar.toggle_reveal`](lua-reference.md#space_bartoggle_reveal),
[`app_bar.toggle_reveal`](lua-reference.md#app_bartoggle_reveal)),
listed under Shortcuts ▸ Built-in ▸ Show & hide ▸ KiwiShelf.

`⌃⌥M` makes the focused window fill its screen and hides the bars
there, until you press it again or move focus to another tiled window
([`toggle_maximized`](lua-reference.md#toggle_maximized)), listed
under Shortcuts ▸ Built-in ▸ Size & float.

`⌃⌥⇧P` is **Toggle Pocket**, and `⌃⌥P` is **Pocket or take out**,
under Shortcuts ▸ Built-in ▸ Pocket
([`toggle_pocket_window`](lua-reference.md#toggle_pocket_window),
[`pocket`](lua-reference.md#pocket)). A pocketed window leaves
the screen and every bar, and comes out on the screen you are on,
floating on every Space. `⌘-Tab` to its app takes it out too, and
KiwiHub's window switcher lists it under **Pocket**.

`⌃⌥⇧⌘1` … `⌃⌥⇧⌘9`, `⌃⌥⇧⌘0` go to that macOS Desktop. Each
Desktop gets its key the first time KiwiDesk sees it, so a key you
delete stays deleted.

With **Shortcuts use** set to `✦`, these defaults sit on Hyper:
`✦` takes the place of `⌃⌥`, and Go to Desktop takes `✦⌥` + digit.
New spaces, new Desktops and later defaults land there too.

Each space digit is bound *by name* and follows a rename;
spaces past the tenth ship without a digit. The set is seeded
only while no shortcut is bound anywhere. An install that already
has shortcuts gets a later default once, at launch, where its
action has no shortcut and its key is free; **Restore…** on the
**Default shortcuts** row puts back the whole set, keeping the
shortcuts you added under **Open applications** and **Lua
bindings** except one sitting on a key a default needs; the
confirmation counts those.

Keys under **Apple Shortcuts** are kept the same way.

**Restore…** puts the defaults back in the profile you are
editing. When another profile has changed them too, the
confirmation names it and asks whether to restore there as well.

### Choosing Your Own Shortcuts

Three things can claim a chord, and they do not lose it the same
way:

- **macOS** wins outright: when a combo is one of its switched-on
  shortcuts, the row never fires.
- **KiwiDesk** wins against an app's menu shortcut; the app loses
  the accelerator but keeps the menu item. A shortcut with no
  menu behind it (`⌥⌘` arrows are next/previous tab in most
  browsers and terminals) costs the capability outright.

**⌘⇥**, **⇧⌘⇥** and **⌘Space** are the exception: a shortcut on one
fires, and macOS loses the chord while it is bound
([Modifiers and Keys](lua-reference.md#modifiers-and-keys)).

`⌃⌥` is the quiet corner macOS and most apps leave alone. `⌥`
alone types characters that vary by layout (`⌥L` is `¬` on a US
keyboard, `@` on a German one); adding `⌃` or `⌘` stops that.
Arrows and digits keep their place on every layout; letters do
not.

### Conflict Detection

The ⚠️ on a row means it duplicates another row in the same
layer or collides with a macOS shortcut. **Those two are the
whole of it**: KiwiDesk cannot see what other apps have bound, so
the safest test of a chord is to bind it and open the app you
would miss it in. A collision with a switched-off macOS shortcut
(Zoom, Invert Colors) keeps the ⚠️ but does not count toward the
banner. A collision with a shortcut every app carries (⌘W, ⌘Q,
⌘H, ⌘M) means your row works and every app loses that item while
it is bound.

It also marks a row whose keys other rows take on each side, so
it never runs.

The recorder **suspends your KiwiDesk shortcuts while it is
open**, so a combo already bound to a window action is recorded
instead of firing.

A recording, a clear or a deleted row takes effect when you
Save, like every other setting; Revert discards it.

### Keyboard Modifiers & Keys

The spelling a stored combo uses (`gui.json`, Lua):

**Modifiers**: `cmd`/`command`, `alt`/`opt`/`option`,
`ctrl`/`control`, `shift`, and `hyper` (`✦`, live once a Hyper
key is set; see [`set_hyper_key`](lua-reference.md#set_hyper_key)).

**Keys**: letters (a–z), digits (0–9), arrows, `home`, `end`,
`pageup`, `pagedown`, `space`, `return`, `tab`, `escape`,
`f1`–`f12`, and punctuation by symbol or name:
`;`/`semicolon`, `,`/`comma`, `.`/`period`, `/`/`slash`,
`\`/`backslash`, `-`/`minus`, `=`/`equal`, `[`/`leftbracket`,
`]`/`rightbracket`, `` ` ``/`grave`/`backtick`,
`'`/`quote`/`apostrophe`.

The numeric keypad's digits are the same keys as the number row.
Its other keys are separate: `keypadplus`, `keypadminus`,
`keypadmultiply`, `keypaddivide`, `keypaddecimal`,
`keypadequals`, `keypadenter`, `keypadclear`. A third-party PC
keypad sends digits only while Num Lock is on.

A combo is one set of modifiers plus exactly one key; multi-key
chords like `cmd+j+k` are not supported — use layers. KiwiDesk
binds the physical key, so switching input sources changes what
the caps print, not which key fires.

A key sequence — a leader chord, then one key after another — is
recorded in Shortcuts ▸ Personal ▸ Key sequences, or written with
[`define_sequence`](lua-reference.md#define_sequence).

A combo can also be a modifier tapped alone, `cmd+cmd` or `rcmd`
([Modifiers and Keys](lua-reference.md#modifiers-and-keys)).

### Actions

- **macOS Desktop rows** sit in their own **macOS Desktops**
  section, one per Desktop you have, on every screen: Go to
  Desktop ships bound, and the moves, under **Move windows to a
  macOS Desktop**, ship unbound. The moves appear only where macOS
  exposes the window-management bridge
  ([macOS Desktops](#macos-desktops-mission-control)); one you have
  bound stays, dimmed. A bound
  row whose Desktop leaves with its screen stays in place,
  dimmed, and works again when the screen is back; a Desktop
  shortcut for an absent Desktop does nothing, while a Space
  shortcut for an absent Space still works: it recreates the
  Space and switches to it. Each row sends the window to the Desktop and nothing
  more; naming the Space it lands in is a Lua/CLI argument,
  `move_to_desktop(3, "mail")` ([Lua
  reference](lua-reference.md#move_to_desktop)).
- **Resize** — a window outside tiling (floated by you, or in a
  Floating space) resizes its own frame in any layout. Held, a
  resize shortcut glides: the first press is one step; after
  your Mac's key-repeat delay the window resizes smoothly, faster
  over the next couple of seconds, scaled to your resize step.
  A floating window grows around its centre;
  an edge against the screen edge or a top bar stays put and the
  whole step goes to the other side. It stops short of both by the
  focus border's width.
- **Applications** — *Open or Focus* focuses a running app's
  window or launches the app, and pressing again cycles its
  windows; which window each press reaches is in
  [`focus_or_spawn`](lua-reference.md#focus_or_spawn). Add the
  same app twice to bind one shortcut per behaviour.

:::unreleased
A move to a macOS Desktop has a row under **macOS Desktops** only
while it has a shortcut, on every macOS version. To bind a new
one, add a binding under **Shortcuts ▸ Personal ▸ Lua bindings**
whose Lua is [`KiwiDesk.move_to_desktop(3)`](lua-reference.md#move_to_desktop),
or `move_to_desktop_and_follow`.
:::

A floating window's resize and move shortcuts run under a bar on
the bottom or a side to the screen's edge; only a bar on the top
edge stops them.

The verb behind *Open or Focus* is now `focus_or_spawn`, formerly
`pull_or_spawn`; shortcuts made here are updated for you.

A window that fills its whole screen — a slide show, a
borderless-fullscreen game or player — is not held clear of the
bars: it stays where its app put it, and both bars hide while it
is in front ([limitations](accepted-limitations.md)).

### Adopt

**Adopt into Visual Editor…** brings the settings, rules and
shortcuts of your `init.lua` into Settings and keeps your custom Lua
live. A shortcut comes across where its action is written inline, as
`function() … end`, one binding to a line.

Adopt brings in one key per action. Where `init.lua` gives an action
more than one, only one comes across — a Space keeps its own digit
where it has one — and Shortcuts ▸ Built-in ▸ Default shortcuts names
each key left out.

### Shortcut Layers

The **+** beside the layer chips defines a layer: a name, an
optional icon, and bindings that shadow the base
shortcuts while it is active. Every layer gets its own `⌃⌥K`
row. Switch layers with `KiwiDesk.switch_layer` ([Lua
reference](lua-reference.md)).

Each binding's **Applies to** says which profiles use it: **All
profiles**, or the profiles ticked. **Remove from** one profile
turns a shared shortcut off there and keeps it everywhere else,
and a profile can put a shared shortcut on another key of its
own. Ticking a profile that uses the key for something else
gives the key to this shortcut there.

A key sequence's **Applies to** is on its first key's row and
covers the whole sequence. Where a sequence and a shortcut would
share one key in a profile, that profile cannot be ticked: the key
is never taken over.

A new layer also carries the `⌃⌥,` Open Settings row.

### Gestures

Settings ▸ Mouse & Trackpad lists every gesture, and
⌃⌥K lists them beside your shortcuts. Every gesture but a tap
works only with its keys held; with no keys held, macOS and your
apps keep the gesture.

:::unreleased
Gestures belong to the layer picked at the top of Mouse & Trackpad
or of Shortcuts, one pick for both, and only the active layer's
fire: a layer that binds no gestures turns them off while it is
active.
:::

- **Two-finger swipes** step after a short travel. A swipe that
  moves focus keeps stepping while your fingers move, with
  **Long two-finger swipes move focus further** on; each step
  goes the way your fingers lead, so right, right, down is one
  movement.

  :::unreleased
  On a Scrolling Space the row follows your fingers instead, and
  focus lands on the nearest window when you lift them.
  :::
- **Three- to five-finger swipes** step after a longer travel, or
  on a quick flick, and take one step per touch.

Every swipe follows macOS's Natural scrolling, save a direction
given its own action.

## macOS Desktops (Mission Control)

**Profiles ▸ Profiles per macOS Desktop** lists the Desktops on
your **main screen** by their Mission Control number. How
Desktops are numbered is in [Spaces &
Desktops](spaces-and-desktops.md#how-desktops-are-numbered). A Desktop you
bound that is not on your main screen carries a **not on main
screen** badge and cannot fire until a screen change makes it
the main screen's; a Desktop that is not there at all carries
**not present** ([Accepted
limitations](accepted-limitations.md)). A binding stays on the
Desktop you gave it when Mission Control renumbers — [A binding
follows its Desktop, not its
number](spaces-and-desktops.md#a-binding-follows-its-desktop-not-its-number).

Under a row, the screen its Desktop is on — for a *not present*
row, the screen it was last seen on.

Where your profiles and your connected screens make more than one
screen count, a **Screen count** menu tops the card, set to your
connected screens; the card shows that count's bindings, and a pick
binds a profile for that count alone ([a binding fires only for
its profile's screen
count](spaces-and-desktops.md#the-main-screen-chooses-the-profile)).

A bound name no saved profile carries sits in a last *Couldn't
load* group; None clears it.

A binding for a screen count none of your profiles knows is listed
under that count below the others, whichever count is picked; None
clears it.

**A binding fires when its Desktop becomes current on your main
screen** (the one with the menu bar) and it holds a profile saved
for your screen count ([Which Profile Loads](#which-profile-loads)). With
"Displays have separate Spaces" on, macOS's default, each screen
switches on its own: a swipe on the main screen switches
profiles, a swipe on a secondary never does.

A Save while editing a stored profile keeps a binding change too.

```mermaid
flowchart TD
    accTitle: Which profile a Desktop switch loads
    accDescr: When your main screen switches to a macOS Desktop, a profile bound to it for these screens activates. With no such binding the current profile stays. A profile you pick by shortcut or menu activates too.
    S["Your main screen switches<br/>to a macOS Desktop"] --> B{"A profile bound<br/>to this Desktop<br/>for these screens?"}
    B -->|"Yes"| A["That profile activates —<br/>its layout, gaps, and rules"]
    B -->|"No binding, or<br/>not for these screens"| K["The current profile<br/>stays active"]
    P["You pick a profile<br/>by shortcut or menu"] --> A
```

A hand-written config declares bindings in `init.lua` with
`bind_profile_to_desktop`. Each Desktop remembers which space it
was on, on every screen, and your main screen's Desktops remember
which window you had focused. A window that takes more than a few
seconds to come back keeps whatever macOS focused ([Accepted
limitations](accepted-limitations.md)).

Where macOS exposes its window-management bridge (present on
macOS 26.6.1, checked 2026-08-18), KiwiDesk can also **drive**
Desktops: `focus_desktop(n)`, `move_to_desktop(n)` and
`move_to_desktop_and_follow(n)` ([Lua
reference](lua-reference.md#focus_desktop)). Where it is absent,
or refuses KiwiDesk as on [macOS 27.3](accepted-limitations.md),
the two moves can refuse a window and log why; KiwiDesk never asks
you to turn SIP off.

There `focus_desktop(n)` still switches: KiwiDesk presses macOS's
own **Switch to Desktop** shortcut, which you need not turn on. The
Go to Desktop rows appear there too. The two moves work there for the
only window of an app; an app with more windows shows why it stays.

## Getting Help

For Lua configuration, see [lua-reference.md](lua-reference.md);
for integration recipes (sketchybar, external commands, …),
[recipes](recipes/index.md); for the CLI, [cli.md](cli.md).

To check your current state in raw form:
```
kiwidesk get_state
kiwidesk get_profile_status
```

To reload your config after editing `init.lua` by hand:
```
kiwidesk reload_config
```

## Troubleshooting

**Accessibility permission missing?**  
Window management pauses: the menu bar icon shows a warning
triangle and the quick menu's **Window Management Paused…** row
reopens the permission tour. Before macOS 27.3, switch KiwiDesk
on under System Settings › Privacy & Security › Accessibility;
management resumes on its own.

On macOS 27.3 and later, use **System & App Protection Override**
there instead. If KiwiDesk is already listed, select it and click −.
Then click +, pick KiwiDesk and choose **Override System
Protections**, not **Choose Apps**.

With only some apps allowed, KiwiDesk stays paused and the
permission tour shows how to allow it fully.

**Permission granted, but nothing is tiled?**  
Granting Accessibility does not start tiling on its own: the
first time, press **Start Tiling** — in the permission tour, the
quick menu or the banner at the top of Settings.

**Settings window won't open, or KiwiDesk seems stuck?**  
Run `kiwidesk service restart` in a terminal, or quit and reopen
KiwiDesk. Launching KiwiDesk while a copy is already running
never starts a second one: the second launch brings the running
instance forward and exits with `already running`.

**Windows come back in the wrong spaces after a restart or wake?**  
**General ▸ Files & Reset ▸ Saved window arrangement ▸ Discard**
clears the remembered arrangement without changing settings.
**All settings ▸ Reset…** below it is the last resort: it deletes every
profile, your spaces, layouts and keybindings and reseeds the
defaults, keeping `init.lua`, your palettes, your saved looks, the
display language, the login item and onboarding; the old files go to
the Trash.

:::unreleased
**All settings ▸ Reset…** keeps the clipboard history too.
:::

**Reporting a bug?**  
**General ▸ Files & Reset ▸ Log**: pick a time range and press
**Export…** to save KiwiDesk's log for it to a file. Make the
problem happen again first: the range counts back from now, and
"since KiwiDesk started" means this run. The file can name your
apps, windows, Spaces, profiles and folders, and show other
personal details, so glance through it before attaching it. The
terminal form is in the [CLI reference](cli.md#exporting-the-log).

:::unreleased
**Report a problem**, at the foot of General and of the Simple
page, opens a GitHub bug report with your KiwiDesk and macOS
versions, screen count and Desktop mode filled in. The exported
log also lists the settings you changed.
:::

It first asks whether to include a log. **Export Log** asks where
to save the range you pick, starting in Downloads, then opens the
report; drag the log in if you want it attached. Nothing is
uploaded for you.

**Shortcut not working?**  
Check Shortcuts for a ⚠️ marker ([Conflict
Detection](#conflict-detection)). If you hand-edited, run
`kiwidesk reload_config`.

**Typo in init.lua?**  
A misspelled function name (`scroll.set_width` for
`scroll.set_slot_size`) does not abort the config: the call is
skipped with a did-you-mean hint and the rest still runs. Every
typo is listed under menu bar › Config Issues….

**Windows aren't tiling?**  
Ensure the space's layout is not Floating and the app is not in
float_rules. KiwiDesk also floats dialogs, panels and windows of a
fixed size on its own. `kiwidesk explain_window <id>` says why one
floats and what would tile it
([`explain_window`](lua-reference.md#explain_window)); `kiwidesk
list_windows` lists the ids. On a hand-written config, make sure `init.lua`
exists and the app is managing tiling (check the banner).

**Profile not loading after a screen change?**  
See [Which Profile Loads](#which-profile-loads). For screens no
profile holds, and with no Desktop binding for that many screens, this
Mac's default for the count loads; with no default, the New Screen Setup window asks ([One Profile on Every Screen
Setup](#one-profile-on-every-screen-setup)).
