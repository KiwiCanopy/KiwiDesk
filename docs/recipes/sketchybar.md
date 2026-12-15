---
title: SketchyBar Integration
description: Build a spaces widget with KiwiDesk events,
  window icons, and click-to-focus.
---

# SketchyBar

The flagship integration: a live spaces widget with click to
focus, window icons per space, and layout-aware styling.

## How the bridge works

KiwiDesk never triggers sketchybar events itself. Instead, you
write a hook in your `init.lua` that listens to KiwiDesk events
and calls `sketchybar --trigger <custom-event>` via
`KiwiDesk.exec`. Your sketchybar items subscribe to that custom
event and update when it fires.

```
KiwiDesk event → init.lua hook → sketchybar --trigger custom-event
                                      ↓
                            sketchybar item script runs
                            (queries get_state, updates display)
```

This decouples the two processes: sketchybar's script runs in
its own Lua sandbox, outside the app watchdog and main-thread
restrictions.

> **Wedged daemon → runaway triggers.**
> `sketchybar --trigger` normally exits in milliseconds. If the
> sketchybar daemon is absent or wedged, the trigger blocks instead
> — and because these hooks fire on *every* KiwiDesk event,
> unbounded fire-and-forget would let thousands of stuck `--trigger`
> processes pile up (re-parented to launchd, some alive for hours),
> measurably loading the scheduler.
>
> `KiwiDesk.exec` bounds this automatically: each trigger gets a
> 30 s default `timeout` and identical in-flight commands are
> deduped, so even a permanently wedged daemon leaves **at most
> one** stuck child per distinct trigger, reaped every 30 s (see
> [`KiwiDesk.exec`](../lua-reference.md#kiwideskexec)). KiwiDesk
> also warns in its log once more than 20 children are outstanding.
>
> If you hit a pile-up from an older config (or a hard-wedged
> daemon), clear the clients and restart the daemon:
>
> ```sh
> pkill -f "sketchybar --trigger"    # clients only, not the daemon
> brew services restart sketchybar
> ```

## Events you can subscribe to

Every event below fires whenever KiwiDesk's state changes. Hook
any of them to keep sketchybar in sync:

| Event | Lua arguments | Fires when |
|---|---|---|
| `space_change` | `space_id`, `mode` | A KiwiDesk space switches |
| `layout_change` | `space_id`, `mode` | Layout mode changes on a space |
| `focus_change` | `window_id`, `app`, `bundle_id` | Focused window changes |
| `monitor_change` | `monitor_count` | Screens connect or disconnect |
| `desktop_change` | `desktop`, `screen`, `main` | A macOS Desktop switches on some screen (`screen` is its number; `main` says whether it is the main screen) |
| `window_created` | `window_id`, `app`, `space`, `reason`, `bundle_id` | A managed window appears ([reasons](../lua-reference.md#events)) |
| `window_destroyed` | `window_id`, `app`, `space`, `reason`, `bundle_id`, `desktop` | A managed window disappears (`closed`/`minimized`/`hidden`/`vanished`); `desktop` names the Desktop holding a `vanished` window, else `nil` |
| `window_moved_to_space` | `window_id`, `app`, `from`, `to`, `bundle_id` | See caveats |
| `layer_change` | `from`, `to` | The active keyboard layer changes (layer names, `default` included) |

:::unreleased
`look_change` (`name`, `worn`, `colors`, `style`) fires when the look
on screen changes: [Follow KiwiDesk's look](#follow-kiwidesks-look).
:::

**Caveats:**

- `window_created` and `window_destroyed` track the *visible
  window set*, not app lifecycle — deminiaturizing and macOS
  Desktop switches also fire them. Filter on the `reason`
  argument to ignore the artifacts (`vanished`/`returned`
  bursts on every Mission Control round-trip). A window closed
  while its Desktop was off-screen sends its corrective
  `closed` when KiwiDesk next reads the Desktops — at the next
  Desktop switch, or within about five seconds — so it fires
  two destroys, `vanished` then `closed`. Keep a
  `desktop_change` handler that re-queries state anyway: it is
  the shape that stays right whatever a consumer filters.
- `space` in Lua callbacks is always a string (the space id).
  A window on an unknown space receives `""` (empty string
  instead of nil, so the argument list doesn't truncate). In
  the CLI JSON event stream, the key is `space_id` and the
  value is `null` for unknown spaces.
- `window_moved_to_space` fires when a window moves to
  another Space through a `move_to_space` command, a drop on
  the Space Bar, a drag onto another screen, gather, a
  KiwiHub Move here, or a Desktop move onto a Desktop already
  on screen. Profile loads, session restores and a late app
  rule's filing stay silent. Don't read the event as proof
  that a `move_to_space` binding ran.

## Minimal recipe

A simple space label + layout mode display:

```lua
KiwiDesk.on("space_change", function(space_id, mode)
    KiwiDesk.exec(
        "sketchybar --trigger kiwi_space_change "
        .. "SPACE=" .. space_id .. " MODE=" .. mode)
end)

KiwiDesk.on("focus_change", function(window_id, app)
    KiwiDesk.exec(
        "sketchybar --trigger kiwi_focus APP='"
        .. app .. "'")
end)

-- macOS Desktop indicator (the number focus_desktop takes). With
-- "Displays have separate Spaces" on, secondary screens report
-- their own switches too — filter on the main screen so the
-- indicator tracks the Desktop that selects profiles:
KiwiDesk.on("desktop_change", function(desktop, screen, main)
    -- `main` is nil on releases before it; there 1 is the main screen.
    if main == false or (main == nil and screen ~= 1) then return end
    KiwiDesk.exec(
        "sketchybar --trigger kiwi_desktop DESKTOP="
        .. desktop)
end)

-- Window icons stay fresh even when focus doesn't change.
-- Reason-filtered: Desktop-switch bursts (vanished/returned)
-- spawn no processes; the desktop_change handler above
-- already refreshes on the round-trip.
for _, event in ipairs({
    "window_created", "window_destroyed",
}) do
    KiwiDesk.on(event, function(id, app, space, reason)
        if reason == "vanished" or reason == "returned" then
            return
        end
        KiwiDesk.exec(
            "sketchybar --trigger kiwi_space_change")
    end)
end
KiwiDesk.on("window_moved_to_space", function()
    KiwiDesk.exec(
        "sketchybar --trigger kiwi_space_change")
end)
```

In your `sketchybarrc`:

```sh
sketchybar --add event kiwi_space_change
sketchybar --add item kiwi_space left
sketchybar --set kiwi_space \
    script="sketchybar --set kiwi_space \
      label=\"\$SPACE (\$MODE)\"" \
    --subscribe kiwi_space kiwi_space_change
```

## Full spaces widget

A complete, production-ready widget with window icons, click
to focus per space, and smart app icon display.

### Architecture overview

The widget creates one item per space, pre-allocates window
icon slots beneath each, and polls state via
`kiwidesk get_state | jq` on every `kiwidesk_update` event. A
cold-start watchdog polls until the first successful read, then
goes event-driven.

### SbarLua item script

Add this to your sketchybar config in a new file (e.g.,
`items/kiwidesk_spaces.lua`) and require it in your main
config:

```lua
-- =============================================================
-- KIWIDESK SPACES WIDGET
-- =============================================================
-- SbarLua handle. This script uses `SBAR` throughout; alias it
-- to whatever your config uses (the SbarLua default global is
-- `sbar`):
local SBAR = require("sketchybar")

-- Binary path: absolute, like JQ below. sketchybar is spawned by
-- launchd with a minimal PATH that usually lacks
-- /opt/homebrew/bin, so a bare "kiwidesk" would not resolve here
-- even though the cask installs it there. Point this at your
-- clone instead if you built from source.
local KIWIDESK = "/opt/homebrew/bin/kiwidesk"
local JQ = "/opt/homebrew/bin/jq"

-- Optional: load an icon map (app name → icon character).
-- This example uses sketchybar-app-font. Define it yourself
-- or comment out if you have your own icon scheme.
-- local icon_map = require("helpers.icon_map")

local function kiwidesk_cmd(args)
    return "'" .. KIWIDESK .. "' " .. args
end

-- =============================================================
-- STATE & ITEM CREATION
-- =============================================================
local spaces_store = {}
local space_item_list = {}
local has_data = false
local space_names = { "1", "2", "3", "4", "5", "6" }
local current_focused_space = "1"

for _, space_key in ipairs(space_names) do
    local space = SBAR.add("item", "space." .. space_key, {
        position = "left",
        icon = { string = space_key },
        label = { drawing = false },
        drawing = true,
    })

    table.insert(space_item_list, space.name)

    local win_items = {}
    spaces_store[space_key] = {
        item = space,
        win_items = win_items,
    }

    local function on_click()
        os.execute(
            kiwidesk_cmd(
              "focus_space " .. space_key)
        )
    end

    space:subscribe("mouse.clicked", on_click)

    -- Pre-allocate 5 window item slots per space
    for i = 1, 5 do
        local win_item = SBAR.add(
            "item",
            "space." .. space_key .. ".win." .. i,
            {
                position = "left",
                icon = { drawing = false },
                label = {
                    string = "",
                    font = {
                        family = "sketchybar-app-font",
                        style = "Regular",
                        size = 14.0,
                    },
                    padding_left = 2,
                    padding_right = 2,
                },
                drawing = false,
            }
        )

        table.insert(space_item_list, win_item.name)
        table.insert(win_items, win_item)

        win_item:subscribe("mouse.clicked", on_click)
    end
end

-- =============================================================
-- UPDATE: QUERY STATE & REFRESH DISPLAY
-- =============================================================
local function update_spaces()
    local handle = io.popen(
        kiwidesk_cmd("get_state")
            .. " 2>/dev/null | " .. JQ .. " -r "
            .. "'.active_space, \"---SPACES---\", "
            .. "(.spaces[] | \"\\(.id):\\(.focused):"
            .. "\\(.windows | join(\",\"))\"), "
            .. "\"---WINDOWS---\", "
            .. "(.windows[] | \"\\(.id):\\(.app):"
            .. "\\(.floating)\")' 2>/dev/null"
    )
    if not handle then
        return
    end

    local active_space = handle:read("*l")
    if not active_space or active_space == "" then
        handle:close()
        return
    end

    local line = handle:read("*l")
    if line ~= "---SPACES---" then
        handle:close()
        return
    end

    has_data = true

    -- Parse spaces: id:focused_window:window1,window2,...
    local spaces = {}
    line = handle:read("*l")
    while line and line ~= "---WINDOWS---" do
        local id, focused_win, windows_str =
            line:match("([^:]+):([^:]*):(.*)")
        if id then
            local window_ids = {}
            if windows_str and windows_str ~= "" then
                for win_id in windows_str:gmatch("([^,]+)") do
                    table.insert(window_ids, tonumber(win_id))
                end
            end
            spaces[id] = {
                focused = tonumber(focused_win),
                windows = window_ids
            }
        end
        line = handle:read("*l")
    end

    -- Parse windows: id:app:floating
    local windows = {}
    line = handle:read("*l")
    while line do
        local id, app, floating =
            line:match("([^:]+):([^:]+):([^:]+)")
        if id and app then
            windows[tonumber(id)] = {
                app = app,
                floating = (floating == "true")
            }
        end
        line = handle:read("*l")
    end
    handle:close()

    current_focused_space = active_space

    -- Update each space and its window items
    for _, space_key in ipairs(space_names) do
        local w = spaces[space_key]
        local is_focused = (space_key == active_space)
        local space_data = spaces_store[space_key]

        if space_data then
            space_data.item:set({
                icon = {
                    color = is_focused and 0xffffffff
                        or 0xff888888
                }
            })

            local win_count = 0
            if w and w.windows and #w.windows > 0 then
                for _, win_id in ipairs(w.windows) do
                    local win = windows[win_id]
                    if win and win_count < 5 then
                        win_count = win_count + 1
                        local win_item =
                            space_data.win_items[win_count]

                        -- Use your icon_map here, or a plain
                        -- app abbreviation:
                        local icon = (win.app or ""):sub(1, 1)

                        local icon_color = is_focused
                            and 0xffffffff or 0xff888888
                        if is_focused and
                           w.focused == win_id then
                            icon_color = 0xff00ff00  -- green
                        end

                        win_item:set({
                            label = {
                                string = icon,
                                color = icon_color,
                            },
                            drawing = true,
                        })
                    end
                end
            end

            -- Hide unused window slots
            for i = win_count + 1, 5 do
                space_data.win_items[i]:set({
                    drawing = false
                })
            end
        end
    end
end

-- =============================================================
-- EVENT SUBSCRIPTION & COLD-START WATCHDOG
-- =============================================================
SBAR.add("event", "kiwidesk_update")

local event_item = SBAR.add("item", { drawing = false })
event_item:subscribe("kiwidesk_update", function()
    update_spaces()
end)

-- Initial update
update_spaces()

-- Self-heal: on a cold start (sketchybar loads before the
-- KiwiDesk socket is ready, e.g., a reload KiwiDesk triggers
-- while loading init.lua), the initial update fails silently.
-- Poll every 2 seconds until the first successful read, then
-- stop and go event-driven.
local watchdog = SBAR.add("item", {
    drawing = false,
    update_freq = 2
})
watchdog:subscribe("routine", function()
    if has_data then
        watchdog:set({ update_freq = 0 })
    else
        update_spaces()
    end
end)
```

### Hooks in init.lua

Wire up the events to trigger sketchybar updates:

```lua
-- Fire kiwidesk_update on all relevant events.
-- desktop_change stays in the list: a window closed while
-- its Desktop was off-screen is reported closed only when
-- KiwiDesk next reads the Desktops, so the Mission Control
-- round-trip re-queries rather than waiting (see the caveats
-- above). monitor_change redraws the bar when a screen
-- connects or disconnects.
for _, event in ipairs({
    "space_change",
    "layout_change",
    "focus_change",
    "desktop_change",
    "monitor_change",
    "window_created",
    "window_destroyed",
    "window_moved_to_space",
}) do
    KiwiDesk.on(event, function()
        KiwiDesk.exec(
            "sketchybar --trigger kiwidesk_update"
        )
    end)
end
```

> **Keep your hooks in init.lua under GUI-managed settings**
>
> When the Settings app takes ownership of your config
> (adopting it into `gui.json`), only the *managed* parts of
> `init.lua` go inert — tiling settings, keybindings, window
> rules. `KiwiDesk.on(...)` event hooks are not managed: they
> keep running from `init.lua` on every reload, and `init.lua`
> stays the only place they can live. Don't delete your
> sketchybar hooks because "the GUI owns the config now" —
> that silently kills the bar.

### Multiple screens

With more than one screen, the widget above brightens only
`active_space`, and every Space item draws on every screen's bar.
Each `get_state` Space also reports `shown` and `display`
([get_state](../lua-reference.md#get_state)), so the widget can
brighten every Space on show and draw each Space on its own
screen's bar, empty Spaces included. These changes to the
widget do it.

First, read the two fields in the jq filter, ahead of the window
list, which stays last:

```lua
            .. "(.spaces[] | \"\\(.id):\\(.focused):"
            .. "\\(.shown):\\(.display):"
            .. "\\(.windows | join(\",\"))\"), "
```

Second, parse them into each Space:

```lua
        local id, focused_win, shown, display, windows_str =
            line:match("([^:]+):([^:]*):(%a+):([^:]*):(.*)")
        if id then
            -- (window_ids as before)
            spaces[id] = {
                focused = tonumber(focused_win),
                shown = (shown == "true"),
                display = tonumber(display),
                windows = window_ids
            }
        end
```

Third, map KiwiDesk's screen ids to SketchyBar's. `display` is
the screen's `list_monitors` id, the same number SketchyBar
reports as `DirectDisplayID`, while an item's `display` property
takes SketchyBar's `arrangement-id`. Add this function above
`update_spaces()`, and build the map on every update, since a
screen's id changes when it reconnects:

```lua
local function arrangement_ids()
    local ids = {}
    for _, d in ipairs(SBAR.query("displays")) do
        ids[d.DirectDisplayID] = d["arrangement-id"]
    end
    return ids
end
```

Then, in the loop that updates each Space, brighten every Space
on show and place the Space and its window slots on its screen:

```lua
    local arrangement = arrangement_ids()
    for _, space_key in ipairs(space_names) do
        local w = spaces[space_key]
        local is_focused = (space_key == active_space)
        local on_show = is_focused or (w ~= nil and w.shown)
        -- A Space on no screen draws on the focused screen.
        local where = (w and arrangement[w.display])
            or "active"
        local space_data = spaces_store[space_key]

        if space_data then
            space_data.item:set({
                display = where,
                icon = {
                    color = on_show and 0xffffffff
                        or 0xff888888
                }
            })
            for _, win_item in ipairs(space_data.win_items) do
                win_item:set({ display = where })
            end
            -- (window slots as before, with on_show in place
            -- of is_focused for icon_color; the green focused
            -- window keeps is_focused)
```

Moving a Space to another screen sends `space_change`, which
redraws the bar.

### Screens split into areas

A screen [split into areas](../lua-reference.md#set_display_areas)
shows one Space per area, and SketchyBar still draws one bar for
the whole screen. With the Multiple screens changes, that bar
brightens each area's Space but lists the Spaces in `space_names`
order, so two areas' Spaces mix. These changes build on those and
group them: each area's Spaces sit together, in the areas' order
across the screen, with a gap between areas. A screen that is not
split keeps one group, as above.

Each [`get_state`](../lua-reference.md#get_state) Space carries
`area`, and `list_monitors` lists each split screen's `areas`. An
area key holds the screen's name and a colon, so the filter writes
the area's place on its screen instead: 0 for the left or top area,
and for every Space on a screen that is not split. When
`list_monitors` fails, or a release has no `areas`, every place is
0 and each screen keeps one group.

First, read `list_monitors` beside `get_state`, and write that
place after `display`. Replace the `io.popen` call in
`update_spaces()`:

```lua
    local handle = io.popen(
        kiwidesk_cmd("get_state") .. " 2>/dev/null | "
            .. JQ .. " -r --arg mon \"$("
            .. kiwidesk_cmd("list_monitors") .. " 2>/dev/null)\" "
            .. "'(($mon | fromjson? // []) "
            .. "| map((.areas // []) | sort_by(.y, .x)"
            .. " | to_entries | map({key: .value.key, value: .key}))"
            .. " | add // [] | from_entries) as $place"
            .. " | .active_space, \"---SPACES---\", "
            .. "(.spaces[] | \"\\(.id):\\(.focused):"
            .. "\\(.shown):\\(.display):"
            .. "\\($place[.area // \"\"] // 0):"
            .. "\\(.windows | join(\",\"))\"), "
            .. "\"---WINDOWS---\", "
            .. "(.windows[] | \"\\(.id):\\(.app):"
            .. "\\(.floating)\")' 2>/dev/null"
    )
```

Second, parse the place into each Space:

```lua
        local id, focused_win, shown, display, area, windows_str =
            line:match(
                "([^:]+):([^:]*):(%a+):([^:]*):(%d+):(.*)")
        if id then
            -- (window_ids as before)
            spaces[id] = {
                focused = tonumber(focused_win),
                shown = (shown == "true"),
                display = tonumber(display),
                area = tonumber(area),
                windows = window_ids
            }
        end
```

Third, add this function above `update_spaces()`. It orders the
items by screen, then area, then their place in `space_names`, and
puts the gap before each area's first Space. The gap replaces the
Space item's own left padding, so set `SPACE_PADDING` to the
`padding_left` your config gives it. The function moves the items
only when the grouping changes:

```lua
local SKETCHYBAR = "/opt/homebrew/bin/sketchybar"
local SPACE_PADDING = 0
local AREA_GAP = 12
local last_order = ""

local function group_by_area(spaces, arrangement)
    local order = {}
    for i, key in ipairs(space_names) do
        local w = spaces[key]
        order[i] = {
            key = key,
            index = i,
            -- A Space on no screen goes last.
            screen = (w and arrangement[w.display]) or math.huge,
            area = (w and w.area) or 0,
        }
    end
    table.sort(order, function(a, b)
        if a.screen ~= b.screen then return a.screen < b.screen end
        if a.area ~= b.area then return a.area < b.area end
        return a.index < b.index
    end)

    local names, gaps = {}, {}
    for i, s in ipairs(order) do
        local prev = order[i - 1]
        local new_area = prev ~= nil and prev.screen == s.screen
            and prev.area ~= s.area
        gaps[i] = new_area and "|" or ""
        table.insert(names, spaces_store[s.key].item.name)
        for _, win_item in ipairs(spaces_store[s.key].win_items) do
            table.insert(names, win_item.name)
        end
    end

    local joined = table.concat(names, " ")
    local grouping = joined .. table.concat(gaps, ",")
    if grouping == last_order then return end
    for i, s in ipairs(order) do
        spaces_store[s.key].item:set({
            padding_left = SPACE_PADDING
                + (gaps[i] ~= "" and AREA_GAP or 0)
        })
    end
    -- Remembered only once the reorder ran, so a failed one retries.
    if os.execute(SKETCHYBAR .. " --reorder " .. joined) then
        last_order = grouping
    end
end
```

Last, call it at the end of `update_spaces()`, after the loop that
updates each Space:

```lua
    group_by_area(spaces, arrangement)
```

Moving a Space to another area sends `space_change`, which redraws
the bar. Splitting a screen or making it whole again can send no event,
and then the bar regroups on the next one; run
`sketchybar --trigger kiwidesk_update` to regroup it at once.

### Cold-start race condition

If sketchybar loads items conditionally (e.g., only when
KiwiDesk is running) and its item loader fires before
KiwiDesk's config process reaches the event loop, the initial
`update_spaces()` call in the item script will fail (the socket
isn't ready). Add a grace period to your loader:

```sh
sleep 1 && sketchybar --add item kiwidesk_spaces right
```

Or use the watchdog above, which polls until the first
successful read.

> **io.popen inside sketchybar's SbarLua**
>
> The sketchybar widget script runs in sketchybar's own Lua
> process, not inside KiwiDesk's. sketchybar bundles its own
> Lua (SbarLua), separate from KiwiDesk's embedded 5.5 VM, and
> it is a normal unrestricted runtime — so `io.popen` is fully
> available. Inside KiwiDesk's Lua VM, `io.popen` is disabled
> to prevent blocking the main thread — use `KiwiDesk.exec`
> with a callback instead (see [Lua
> reference](../lua-reference.md)).

## Match the bar's theme

A theme picker in your bar can repaint KiwiDesk too: its colours
and the KiwiShelf font are CLI commands. One script holds the
themes, and a picker item runs it.

```sh
#!/bin/sh
# ~/.config/sketchybar/kiwidesk-theme.sh <theme>   (chmod +x it)
k() { kiwidesk "$@" >/dev/null || echo "kiwidesk $1 failed" >&2; }

case "$1" in
  gruvbox)
    ring="#D79921"; accent="#D79921"; focus="#83A598"
    fill="#1E1E2EFA"; font="Charter" ;;
  blue)
    ring="#15BDF9"; accent="#15BDF9"; focus="#FF7F00"
    fill="#021254FA"; font="Avenir Next" ;;
  profile)
    # Back to the profile. These are KiwiDesk's shipped defaults:
    # replace them with your own profile's values.
    ring="#4A9816"; accent="#8DB354"; focus="#C2790A"
    fill="#14201CB3"; font="System" ;;
  *) exit 1 ;;
esac

k border.set_focused_color "$ring"
k kiwishelf.set_highlight_color "$accent"
k kiwishelf.set_active_item_color "$accent"
k space_bar.set_focused_item_color "$focus"
k kiwishelf.set_fill_color "$fill"
k kiwishelf.set_font_family "$font"
```

```lua
local picker = SBAR.add("item", "theme_picker", {
    position = "right",
    icon = { string = "󰏘" },
    click_script = "sketchybar --set theme_picker popup.drawing=toggle",
})
SBAR.add("item", "theme.gruvbox", {
    position = "popup." .. picker.name,
    label = { string = "Gruvbox" },
    click_script = "$CONFIG_DIR/kiwidesk-theme.sh gruvbox",
})
```

What to know:

- **The commands change the live look, and only until the next
  profile apply.** Loading a profile, a Desktop binding switching
  profiles, a screen-count change, `reload_config` and a KiwiDesk
  restart all put the profile's look back, which is why the
  script carries a `profile` entry. The reverse holds too:
  `save_profile` after a theme pick saves that theme into the
  profile.
- **With Liquid Glass on, the fill tints the glass**
  ([`kiwishelf.set_fill_color`](../lua-reference.md#kiwishelf-colours)).
  A bar's usual faint wash (`0x40` alpha) barely tints it; a
  theme's solid pill colour reads as tinted glass.
- **KiwiDesk takes a font's family name**
  ([`kiwishelf.set_font_family`](../lua-reference.md#kiwishelfset_font_family)).
  If the bar uses the same font, give sketchybar the family's real
  style name: Charter's regular face is `Roman` and Apple
  Chancery's only style is `Chancery`, and sketchybar falls back to
  the system font without a word on a style the family lacks.

:::unreleased

## Follow KiwiDesk's look

The other way round: the bar repaints when KiwiDesk's look changes.
[`look_change`](../lua-reference.md#events) hands your `init.lua`
every color, and the hook passes on the ones the bar needs.
A KiwiDesk color is `#RRGGBB` or `#RRGGBBAA`, its `#` missing where
a setter was given none; SketchyBar takes `0xAARRGGBB`:

```lua
local function argb(hex)
    local rgb, alpha = (hex or ""):match("^#?(%x%x%x%x%x%x)(%x*)$")
    if not rgb then return nil end -- "" is Automatic
    return "0x" .. (#alpha == 2 and alpha or "ff") .. rgb
end

KiwiDesk.on("look_change", function(name, worn, colors)
    local fill = argb(colors["kiwishelf.fill_color"])
    local accent = argb(colors["kiwishelf.active_item_color"])
    if not (fill and accent) then return end
    KiwiDesk.exec("sketchybar --trigger kiwi_look FILL="
        .. fill .. " ACCENT=" .. accent)
end)
```

In your `sketchybarrc`:

```sh
sketchybar --add event kiwi_look
sketchybar --add item kiwi_look left
sketchybar --set kiwi_look drawing=off updates=on \
    script='[ "$SENDER" = kiwi_look ] && sketchybar \
      --bar color=$FILL --set "/.*/" icon.color=$ACCENT' \
    --subscribe kiwi_look kiwi_look
```

A bar that starts after KiwiDesk missed the launch event: read
[`look.current`](../lua-reference.md#lookcurrent) once when it loads.

If you also use the theme picker above, let this handler paint only
the bar. Running the picker's script from it would replace the look
you just picked.

:::
