import AppKit
import Foundation

/// The command dispatch switch. `KiwiCore.execute` (in
/// `KiwiCore+Execute.swift`) is the ONE caller — every entry
/// point routes through its tally wrapper, which
/// `HoldGlideEligibilitySeamTests` pins.
extension KiwiCore {
    func dispatchCommand(
        _ command: String,
        args: [JSONValue]
    ) -> CommandResponse {
        // Before every prefix arm: an arm of its own answers a
        // retired name "unknown command" (#3991).
        if let retired = APIReference.retirement(of: command) {
            return .fail(retired)
        }
        // Fail closed before dispatch when a focused-window command
        // is issued while an ignored panel or unmanaged app holds
        // the foreground (#292). Inert until `start()` wires the
        // provider, so this never fires in unit tests.
        if let denial = focusedCommandDenial(for: command, args) {
            return denial
        }
        switch command {
        case "focus":
            return focusRecordingFlight(args)
        case "swap":
            return swapCommand(args)
        case "swap_here":
            return swapHereCommand(args)
        case Self.moveToWindowCommand, Self.moveToWindowFollowingCommand:
            return moveToWindow(command, args)
        case Self.undoLayoutCommand: return takeLayoutStep(.undo)
        case Self.redoLayoutCommand: return takeLayoutStep(.redo)
        case "focus_window":
            return focusWindowRecordingFlight(args)
        case "focus_space":
            return focusSpace(args)
        case "focus_spaces":
            return focusSpaces(args)
        case "focus_space_back":
            return focusSpaceInHistory(by: -1)
        case "focus_space_forward":
            return focusSpaceInHistory(by: 1)
        case "focus_space_last":
            return focusSpaceLast()
        case "focus_space_previous":
            return focusSpaceInOrder(by: -1)
        case "focus_space_next":
            return focusSpaceInOrder(by: 1)
        case "focus_display_last":
            return focusDisplayLast()
        case "focus_display":
            return focusDisplay(args)
        case "move_to_display_last":
            return moveToDisplayLast(follow: false)
        case "move_to_display_last_and_follow":
            return moveToDisplayLast(follow: true)
        case "move_to_display":
            return moveToDisplay(args, follow: false)
        case "move_to_display_and_follow":
            return moveToDisplay(args, follow: true)
        case "move_to_space":
            return moveToSpace(command, args, follow: false)
        case "move_to_space_and_follow":
            return moveToSpace(command, args, follow: true)
        case Self.moveFollowingLineupCommand:
            return moveFollowingLineup(command, args)
        case "focus_desktop":
            return focusDesktop(args)
        case "move_to_desktop":
            return moveToDesktop(command, args, follow: false)
        case "move_to_desktop_and_follow":
            return moveToDesktop(command, args, follow: true)
        case "move_space_to_display":
            return moveSpaceToDisplay(args)
        case "pin_space_to_display":
            return pinSpaceToDisplay(args)
        case "unpin_space":
            return unpinSpace(args)
        case Self.renumberScreenCommand: return renumberScreen(args)
        case "set_display_areas":
            return setDisplayAreas(args)
        case "set_display_area_name":
            return setDisplayAreaName(args)
        case "create_space":
            return createSpace(args)
        case Self.newSpaceCommand: return newSpace()
        case Self.temporaryStepCommand: return focusTemporarySpace()
        case "delete_space":
            return deleteSpace(args)
        case "reset_space_overrides", Self.renameSpaceCommand,
            Self.moveSpaceCommand, Self.renameLineupCommand,
            Self.moveLineupCommand:
            return arrangementCommand(command, args)
        case Self.defineLineupCommand, Self.deleteLineupCommand:
            return lineupCommand(command, args)
        case Self.newLineupCommand: return newLineup()
        case Self.focusLineupCommand, Self.focusLineupNextCommand,
            Self.focusLineupPreviousCommand, Self.focusLineupLastCommand:
            return lineupFocusCommand(command, args)
        case Self.focusSpaceShowingLineupCommand:
            return focusSpaceShowingLineup(args)
        case Self.focusSpaceOrLineupLastCommand:
            return focusSpaceOrLineupLast()
        case "make_floating":
            return setFloating(command, args, true)
        case "make_tiled":
            return setFloating(command, args, false)
        case "toggle_floating":
            return toggleFloating(command, args)
        case "new_window", "close_window", Self.minimizeWindowCommand,
            Self.unminimizeWindowCommand:
            return windowAction(command, args)
        case Self.quitAppCommand, Self.hideAppCommand,
            Self.unhideAppCommand:
            return namingBundleID(appAct(command, args), args)
        case "make_sticky":
            return setFocusedSticky(.global)
        case "make_display_sticky":
            return setFocusedSticky(.display)
        case "make_unsticky":
            return setFocusedSticky(.none)
        case "toggle_sticky":
            return toggleFocusedSticky(.global)
        case "toggle_display_sticky":
            return toggleFocusedSticky(.display)
        case "toggle_maximized":
            return toggleMaximized(args)
        case "toggle_tiling":
            return toggleTilingCommand(args)
        case "set_tiling":
            return setTilingCommand(args)
        case "pocket":
            return pocketCommand(args)
        case "toggle_pocket_window":
            return togglePocketWindowCommand(args)
        case "pocket_app":
            return namingBundleID(pocketAppCommand(args), args)
        case "override_sticky_reach":
            return setFocusedStickyReach(args)
        case "resize":
            return resize(args)
        case "center_floating":
            return centerFloating()
        case "move_floating":
            return moveFloating(args)
        case "size_floating":
            return sizeFloating(args)
        case "move_to_track":
            return moveToTrack(args)
        case "track.swap":
            // An action, not a config setter: dispatched here
            // (not via layoutCommand's forced-retile trailer)
            // so it self-retiles under `on_window_swap`, the
            // same policy as its sibling `move_to_track`.
            return trackSwap(args)
        case "focus_or_spawn", "spawn_new":
            let isNew = command == "spawn_new"
            return namingBundleID(launch(args, newInstance: isNew), args)
        case "focus_app_window":
            return focusAppWindow(args)
        case "focus_space_window":
            return focusSpaceWindow(args)
        case "open_in_background":
            return namingBundleID(openInBackground(args), args)
        case "gather":
            return namingBundleID(gather(args), args)
        case "move_here":
            return namingBundleID(moveHereCommand(args), args)
        case "run_shortcut":
            return runShortcut(args)
        case "set_mode":
            return setMode(args)
        case "cycle_mode":
            return cycleMode(args)
        case "set_mode_cycle":
            return setModeCycle(args)
        case "set_gap_global", "set_gap_override":
            return setGaps(command, args)
        case "set_min_window_size":
            return setMinWindowSize(args)
        case "set_min_window_size_override":
            return setMinWindowSizeOverride(args)
        case "set_swap_skips_cascade":
            return setSwapSkipsCascade(args)
        case "set_float_placement":
            return setFloatPlacement(args)
        case "set_float_size":
            return setFloatSize(args)
        case "set_float_scale_on_display_change":
            return setFloatScaleOnDisplayChange(args)
        case "set_resize_step":
            return setResizeStep(args)
        case "set_refusal_sound":
            return setRefusalSound(args)
        case "set_desktop_cue":
            return setDesktopCue(args)
        case "set_hyper_key":
            return setHyperKey(args)
        case "set_modifier_sides":
            return setModifierSides(args)
        case Self.setShortcutBaseCommand: return setShortcutBase(args)
        case Self.setReachCommand: return setReach(args)
        case Self.takeOverHyperRemapCommand: return takeOverHyperRemap()
        case Self.exportSetupCommand: return runExportSetup(args)
        case Self.restoreSetupCommand: return runRestoreSetup(args)
        case Self.resetAllSettingsCommand:
            return runResetAllSettings()
        case Self.discardSavedArrangementCommand:
            return runDiscardSavedArrangement()
        case "set_tiling_start_global":
            return setTilingStartGlobal(args)
        case "set_mode_cue":
            return setModeCue(args)
        case "set_space_transition":
            return setSpaceTransition(args)
        case "set_space_scroll_transition":
            return setSpaceScrollTransition(args)
        case "set_space_slide_duration":
            return setSpaceSlideDuration(args)
        case "set_space_history":
            return setSpaceHistory(args)
        case "set_focus_wrap":
            return setFocusWrap(args)
        case "set_float_automatically":
            return setFloatAutomatically(args)
        case "set_shortcut_panel_liquid_glass":
            return setShortcutPanelLiquidGlass(args)
        case "help", "list_commands":
            // Without a name, the whole surface (#1033).
            return APIReference.helpResponse(
                for: args.first?.stringValue
            )
        case "version":
            return .ok(
                .object([
                    "version": .string(
                        KiwiDeskVersion.semantic
                    ),
                    "commit": .string(KiwiDeskVersion.commit),
                ])
            )
        case "get_state":
            return .ok(stateJSON())
        case Self.configStatusCommand:
            return .ok(configStatusJSON())
        case Self.getSettingsCommand:
            return getSettings(args)
        case "explain_window":
            return explainWindow(args)
        case "explain_app":
            return explainApp(args)
        case "get_work_counters":
            return .ok(
                tiler.meter.report(
                    reset: args.first?.boolValue ?? false
                )
            )
        case PrivatePathSelfTest.command:
            return selfTest()
        case "get_layout_info":
            return layoutInfo()
        case "list_monitors":
            return listMonitors()
        case "list_windows":
            return listWindows(args)
        case "debug_log":
            onLog(args.first?.stringValue ?? "")
            return .ok()
        case "reload_config":
            // Deferred: Lua may be calling us right now, and
            // reloading destroys the running VM.
            Task { @MainActor [weak self] in
                self?.loadConfig()
            }
            return .ok(.string("reloading"))
        case let sync where Self.syncCommands.contains(sync):
            return syncCommand(command, args)
        case let app where Self.isAppCommand(app):
            return appCommand(command, args)
        case ServiceManager.prepareRestartCommand:
            return .ok(
                .object(["in_place": .bool(prepareServiceRestart())])
            )
        case "save_profile", "load_profile",
            "delete_profile", "set_default_profile",
            "list_profiles", "get_profile_status":
            return profileCommand(command, args)
        case "list_monitor_sets", "forget_monitor_set":
            return monitorSetCommand(command, args)
        case "rename_profile", "copy_profile", "claim_monitor_set",
            Self.restoreStarterCommand:
            return profileFileCommand(command, args)
        case Self.keepSettingsCommand:
            return keepSettings(args)
        case Self.revertSettingsCommand:
            return revertSettings(args)
        case "bind_profile_to_desktop":
            return bindProfileToDesktop(args)
        case "unbind_profile_from_desktop":
            return unbindProfileFromDesktop(args)
        case let quit where quit.hasPrefix("quit."):
            // Read only when the app stops, so not through
            // `layoutCommand`, which retiles; `track.swap` likewise.
            return quitCommand(command, args)
        case let hub where hub.hasPrefix("kiwihub."):
            // No window moves: the GUI shows a panel (#2265).
            return kiwiHubCommand(command, args)
        case let overview where overview.hasPrefix("space_overview."):
            // No window moves: the GUI shows its panels (#4528).
            return spaceOverviewCommand(command, args)
        case let clip where clip.hasPrefix("clipboard."):
            // No window moves: a history of copies (#4167).
            return clipboardCommand(command, args)
        case let vision where vision.hasPrefix("kiwivision."):
            // No window moves: the plates re-draw, nothing else.
            return visionCommand(command, args)
        case let key where key.hasPrefix("shortcut."):
            return shortcutCommand(command, args)
        case "switch_layer":
            return switchLayerCommand(args)
        case let layer where layer.hasPrefix("layer."):
            return layerCommand(command, args)
        case let rule where rule.hasPrefix("app_rule."):
            // A rule changes where the NEXT window goes; a float
            // rule re-checks open windows, whose events retile.
            return appRuleCommand(command, args)
        case let look where look.hasPrefix("look."):
            // Its own retile where a look is worn; the rest move
            // nothing (#1685).
            return lookCommand(command, args)
        case let palette where palette.hasPrefix("palette."):
            return paletteCommand(command, args)
        case let gesture where gesture.hasPrefix("scroll_gesture."):
            // No window moves: the tap's settings change, nothing
            // else, so no retile trailer (#1656).
            return scrollGestureCommand(command, args)
        // No window moves, only bindings change (#3199).
        case let gesture where gesture.hasPrefix("gesture."):
            return gestureCommand(command, args)
        case let quiet where Self.isQuietSetting(quiet):
            // No window moves (#4003, #4321).
            return quietSettingCommand(command, args)
        default:
            return layoutCommand(command, args)
        }
    }
}
