---
title: Actions
description: The actions KiwiDesk can run from a key.
---

# Actions

Each action below can be bound to a key with `bind`. The link opens its arguments in the [Lua reference](lua-reference.md). Settings and queries are listed by `kiwidesk list_commands --kind setting` and `--kind query` ([CLI & IPC](cli.md#discovering-commands)).

## KiwiDesk

| Action | What it does |
|---|---|
| [`focus`](lua-reference.md#focus) | Moves keyboard focus to the neighboring window. |
| [`swap`](lua-reference.md#swap) | Swaps the focused or named window with a neighbor; ids in place of direction swap two windows. |
| [`swap_here`](lua-reference.md#swap_here) | Brings the window an id names into your slot and focuses it; yours takes its place. |
| [`focus_window`](lua-reference.md#focus_window) | Focuses a window by id, switching to its Space where another Space holds it. |
| [`focus_space`](lua-reference.md#focus_space) | Switches to a Space, hiding the current Space's windows. |
| [`focus_spaces`](lua-reference.md#focus_spaces) | Shows one Space per area at once: a table and the Space to focus, or one Space per argument. |
| [`focus_space_and_show_lineup`](lua-reference.md#focus_space_and_show_lineup) | Switches to a Space and shows a lineup that holds it, in one switch. |
| [`focus_space_back`](lua-reference.md#focus_space_back--focus_space_forward) | Goes back to the Space shown before, along the history space_history names. |
| [`focus_space_forward`](lua-reference.md#focus_space_back--focus_space_forward) | Goes forward again along the Space history, after focus_space_back. |
| [`focus_space_last`](lua-reference.md#focus_space_last) | Goes to the Space you were on before, like Cmd-Tab for Spaces; repeated, it toggles between two. |
| [`focus_space_temporary`](lua-reference.md#focus_space_temporary) | Goes to the temporary Space used last, then to the next one; makes one if none is there. |
| [`focus_space_previous`](lua-reference.md#focus_space_previous--focus_space_next) | Switches to the previous Space in the focused screen's order, stopping at the first. |
| [`focus_space_next`](lua-reference.md#focus_space_previous--focus_space_next) | Switches to the next Space in the focused screen's order, stopping at the last. |
| [`focus_display_last`](lua-reference.md#focus_display_last--focus_display) | Goes to the screen you were on before, like Cmd-Tab for screens. |
| [`focus_display`](lua-reference.md#focus_display_last--focus_display) | Goes to the nearest screen in a direction, stopping at the last. |
| [`move_to_space`](lua-reference.md#move_to_space) | Moves the focused window, or the one a window id names, to a Space without following it. |
| [`move_to_space_and_follow`](lua-reference.md#move_to_space_and_follow) | Moves the focused window, or the one a window id names, to a Space and switches to it. |
| [`move_to_space_and_follow_lineup`](lua-reference.md#move_to_space_and_follow_lineup) | Moves the focused or named window to a Space and shows a lineup that holds it. |
| [`move_to_window`](lua-reference.md#move_to_window) | Moves the focused or named window directly before or after another one; join_before and join_after share its column in a scrolling Space. |
| [`move_to_window_and_follow`](lua-reference.md#move_to_window_and_follow) | Moves the focused or named window directly before or after another one, or into its column, and goes there. |
| [`move_to_display_last`](lua-reference.md#move_to_display_last--move_to_display) | Moves the focused window to the screen you were on before, without following it. |
| [`move_to_display_last_and_follow`](lua-reference.md#move_to_display_last_and_follow--move_to_display_and_follow) | Moves the focused window to the screen you were on before and follows it. |
| [`move_to_display`](lua-reference.md#move_to_display_last--move_to_display) | Moves the focused window to the nearest screen in a direction, without following it. |
| [`move_to_display_and_follow`](lua-reference.md#move_to_display_last_and_follow--move_to_display_and_follow) | Moves the focused window to the nearest screen in a direction and follows it. |
| [`focus_desktop`](lua-reference.md#focus_desktop) | Switches to a macOS Desktop, exactly as a swipe would. |
| [`move_to_desktop`](lua-reference.md#move_to_desktop) | Moves the focused or named window to a macOS Desktop, and into a Space when one is named. |
| [`move_to_desktop_and_follow`](lua-reference.md#move_to_desktop_and_follow) | Moves the focused or named window to a macOS Desktop, into a Space if named, and follows it. |
| [`move_space_to_display`](lua-reference.md#move_space_to_display) | Moves a Space to another screen, named by number, fingerprint or name, and shows it there. |
| [`create_space`](lua-reference.md#create_space) | Makes a Space; temporary unless scope is profile, which may take the optional mode's place. |
| [`new_space`](lua-reference.md#new_space) | Makes a temporary Space next to the current one and goes there. |
| [`delete_space`](lua-reference.md#delete_space) | Removes a Space after rehoming its windows; scope profile removes it from the profile too. |
| [`new_lineup`](lua-reference.md#new_lineup) | Makes a new temporary Space in each area and shows them together as a temporary lineup. |
| [`focus_lineup`](lua-reference.md#focus_lineup--focus_lineup_next--focus_lineup_previous--focus_lineup_last) | Shows a lineup, one Space per area, in one switch; the focus goes to its focus area or stays. |
| [`focus_lineup_next`](lua-reference.md#focus_lineup--focus_lineup_next--focus_lineup_previous--focus_lineup_last) | Shows the next lineup for these screens, in definition order; wraps unless focus_wrap is off. |
| [`focus_lineup_previous`](lua-reference.md#focus_lineup--focus_lineup_next--focus_lineup_previous--focus_lineup_last) | Shows the previous lineup for these screens in definition order; wraps unless focus_wrap is off. |
| [`focus_lineup_last`](lua-reference.md#focus_lineup--focus_lineup_next--focus_lineup_previous--focus_lineup_last) | Shows the lineup last left, or the one a change of one area broke; repeated, it toggles. |
| [`focus_space_or_lineup_last`](lua-reference.md#focus_space_or_lineup_last) | Reverts the last switch, a Space or a whole lineup; repeated, it toggles. |
| [`make_floating`](lua-reference.md#make_floating) | Marks the focused window, or the one a window id names, as floating above the tiles. |
| [`make_tiled`](lua-reference.md#make_tiled) | Tiles the focused or named window, a float rule's too; refused where detection floats it. |
| [`toggle_floating`](lua-reference.md#toggle_floating) | Flips the focused or named window between floating and tiled, refused as make_tiled is. |
| [`new_window`](lua-reference.md#new_window) | Asks the focused or named window's app for a new window; success means asked. |
| [`close_window`](lua-reference.md#close_window) | Presses the focused or named window's close button; success means asked. |
| [`minimize_window`](lua-reference.md#minimize_window) | Minimizes the focused or named window; success means asked. |
| [`unminimize_window`](lua-reference.md#unminimize_window) | Brings a minimized window back without going to it; success means asked. |
| [`quit_app`](lua-reference.md#quit_app) | Asks an app to quit, never forcing it; success means asked. |
| [`hide_app`](lua-reference.md#hide_app--unhide_app) | Hides an app; success means asked. |
| [`unhide_app`](lua-reference.md#hide_app--unhide_app) | Shows a hidden app again without going to it; success means asked. |
| [`make_sticky`](lua-reference.md#make_sticky) | Marks the focused window globally sticky across all screens. |
| [`make_display_sticky`](lua-reference.md#make_display_sticky) | Marks the focused window sticky to its home screen. |
| [`make_unsticky`](lua-reference.md#make_unsticky) | Clears the focused window's sticky state. |
| [`toggle_sticky`](lua-reference.md#toggle_sticky) | Flips the focused window between globally sticky and off. |
| [`toggle_display_sticky`](lua-reference.md#toggle_display_sticky) | Flips the focused window between screen-sticky and off. |
| [`toggle_maximized`](lua-reference.md#toggle_maximized) | Maximizes the focused window, or one axis at a share or "NNNpt", until toggled or refocused. |
| [`toggle_tiling`](lua-reference.md#toggle_tiling) | Turns a Space's tiling off or back on, the active Space's when none is named. |
| [`pocket`](lua-reference.md#pocket) | Pockets or takes out the next pocket window, or pockets the window an id names. |
| [`toggle_pocket_window`](lua-reference.md#toggle_pocket_window) | Marks the focused or named window as the pocket window, floating it, or unmarks it, tiling it. |
| [`pocket_app`](lua-reference.md#pocket_app) | Takes an app's own pocket window out or puts it away, or opens a new window of the app there. |
| [`override_sticky_reach`](lua-reference.md#override_sticky_reach) | Overrides Desktop reach for the focused sticky window; auto follows sticky.set_desktop_reach. |
| [`resize`](lua-reference.md#resize) | Resizes the focused window along the x or y axis. |
| [`center_floating`](lua-reference.md#center_floating) | Moves the focused floating window to the middle of its screen, clear of the bars, at its size. |
| [`move_floating`](lua-reference.md#move_floating) | Moves the focused floating window along x or y by a delta in points, positive y moving down. |
| [`size_floating`](lua-reference.md#size_floating) | Sizes the focused floating window about its centre: width and height, or neither. |
| [`move_to_track`](lua-reference.md#move_to_track) | Moves the focused window one track, or one scrolling column or row, along; takes prev or next. |
| [`focus_or_spawn`](lua-reference.md#focus_or_spawn) | Focuses an app's window, or launches a new instance. |
| [`focus_app_window`](lua-reference.md#focus_app_window) | Focuses the focused app's next or previous window, on any Space, screen or Desktop. |
| [`focus_space_window`](lua-reference.md#focus_space_window) | Focuses the Space's next or previous window, along the row on Scrolling and Monocle. |
| [`spawn_new`](lua-reference.md#spawn_new) | Launches a new instance of an app by bundle identifier. |
| [`open_in_background`](lua-reference.md#open_in_background) | Opens an app without taking focus, in a Space or on a Desktop you name, or where you are. |
| [`gather`](lua-reference.md#gather) | Moves every window of an app into the Space you are on; windows on other Desktops stay there. |
| [`move_here`](lua-reference.md#move_here) | Moves an app's most recently focused window into the Space you are on, or opens the app. |
| [`run_shortcut`](lua-reference.md#run_shortcut) | Runs one of your Apple Shortcuts by its name in the Shortcuts app. |
| [`switch_layer`](lua-reference.md#switch_layer) | Makes a defined keybinding layer the active one. |
| [`set_mode`](lua-reference.md#set_mode) | Sets a Space's layout mode; omit the Space to set the active one. |
| [`cycle_mode`](lua-reference.md#cycle_mode) | Moves the focused Space to the next layout in the cycle list, or the previous one. |
| [`reset_layout_sizing`](lua-reference.md#reset_layout_sizing) | Undoes manual resizes back to the profile: the active Space, one by id, or every one with `all`. |
| [`undo_layout`](lua-reference.md#undo_layout) | Takes back the active Space's last layout change: a swap, move, resize, layout switch or drag. |
| [`redo_layout`](lua-reference.md#redo_layout) | Makes the change `undo_layout` took back again. |
| [`debug_log`](lua-reference.md#debug_log) | Writes a message to the unified log. |
| [`reload_config`](lua-reference.md#reload_config) | Reloads the configuration file from disk. |
| [`open_settings`](lua-reference.md#open_settings) | Opens the Settings window and brings it to the front, on the page given. |
| [`open_config_issues`](lua-reference.md#open_config_issues) | Opens the Config Issues window, as the menu bar does. |
| [`open_whats_new`](lua-reference.md#open_whats_new) | Opens What's new on the release given, or the running one. |
| [`check_for_updates`](lua-reference.md#check_for_updates) | Checks for updates; installing stays in the update window. |
| [`save_profile`](lua-reference.md#save_profile-load_profile-delete_profile-set_default_profile) | Saves the current configuration to a profile, which claims the connected screen setup. |
| [`load_profile`](lua-reference.md#save_profile-load_profile-delete_profile-set_default_profile) | Loads a profile; claims the connected setup at a known count, else places Spaces as suggested. |
| [`rename_profile`](lua-reference.md#rename_profile-copy_profile) | Renames a saved profile; refuses a name another profile has. |
| [`copy_profile`](lua-reference.md#rename_profile-copy_profile) | Copies a saved profile under a free name; the copy holds no screen setup until it is loaded. |
| [`delete_profile`](lua-reference.md#save_profile-load_profile-delete_profile-set_default_profile) | Deletes a saved profile. |
| [`claim_monitor_set`](lua-reference.md#claim_monitor_set) | Gives a known screen setup, named by all its screen fingerprints, to a profile. |
| [`forget_monitor_set`](lua-reference.md#list_monitor_sets-forget_monitor_set) | Forgets a stored screen setup, named by all its screen fingerprints; refuses the connected one. |
| [`exec`](lua-reference.md#kiwideskexec) | Runs a shell command in the background, calling back when it exits. |

## app_bar

| Action | What it does |
|---|---|
| [`app_bar.toggle_reveal`](lua-reference.md#app_bartoggle_reveal) | Shows or hides the App Bar over the windows on the active Space's screen. |

## clipboard

| Action | What it does |
|---|---|
| [`clipboard.switch_history`](lua-reference.md#clipboardswitch_history) | Turns the clipboard history on or off; off deletes it whole, favorites and key included. |
| [`clipboard.clear_history`](lua-reference.md#clipboardclear_history) | Deletes a range of the clipboard history for good; custom takes two days, YYYY-MM-DD. |
| [`clipboard.use_default_settings`](lua-reference.md#clipboarduse_default_settings) | Replaces clipboard settings that can't be read; the defaults may delete older items. |
| [`clipboard.retry`](lua-reference.md#clipboardretry) | Tries again to open the clipboard history; macOS may ask for the keychain password. |

## kiwihub

| Action | What it does |
|---|---|
| [`kiwihub.show`](lua-reference.md#kiwihubshow) | Opens KiwiHub on a side, switches it there, or closes it if that side is open. |
| [`kiwihub.show_last_app`](lua-reference.md#kiwihubshow_last_app) | Opens the window switcher on the app used last, or steps it to the next app while it is up. |

## kiwivision

| Action | What it does |
|---|---|
| [`kiwivision.toggle`](lua-reference.md#kiwivisiontoggle) | Turns KiwiVision on or off; named, turns that lens on, or off while it is on. |

## look

| Action | What it does |
|---|---|
| [`look.show_picker`](lua-reference.md#lookshow_picker) | Opens the look picker on the focused screen, or closes it if it is open. |

## pocket

| Action | What it does |
|---|---|
| [`pocket.toggle_list`](lua-reference.md#pockettoggle_list) | Opens the pocket's list on the active Space's screen to pick a window by keyboard, or closes it. |

## space_bar

| Action | What it does |
|---|---|
| [`space_bar.toggle_reveal`](lua-reference.md#space_bartoggle_reveal) | Shows or hides the Space Bar over the windows on the active Space's screen. |

## space_overview

| Action | What it does |
|---|---|
| [`space_overview.show`](lua-reference.md#space_overviewshow) | Opens the Space overview, a picture of every Space, or closes it if it is open. |
| [`space_overview.open_permission`](lua-reference.md#space_overviewopen_permission) | Opens macOS's step to allow live window previews in the Space overview. |

## stack

| Action | What it does |
|---|---|
| [`stack.promote`](lua-reference.md#stackpromote) | Moves the focused window to the master zone. |
| [`stack.demote`](lua-reference.md#stackdemote) | Moves the focused window out of the master zone. |
| [`stack.toggle_stack_position`](lua-reference.md#stacktoggle_stack_position) | Flips a Space's stack zone to the other side on the Desktop shown now, for the session. |

## track

| Action | What it does |
|---|---|
| [`track.swap`](lua-reference.md#trackswap) | Swaps the focused window's track, or scrolling column or row, with the next one along; takes prev or next. |

