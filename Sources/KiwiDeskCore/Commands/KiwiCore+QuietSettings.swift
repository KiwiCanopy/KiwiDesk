import Foundation

/// Setters that move no window (#4003): dispatched outside
/// `layoutCommand`, whose trailer forces an apply pass.
extension KiwiCore {
    /// The groups whose every setter is read later: as a window
    /// moves, as the pointer does, or as a drag marker shows.
    private static let quietPrefixes = ["animations.", "mouse.", "drag."]

    private static let quietSettings: Set<String> = [
        "enable_wake_restore", "set_wake_restore_delay",
        "set_fallback_space", "set_mouse_resize", "set_new_space_mode",
        "set_new_window_placement_override",
        "maximize.set_follow_focus",
        // Which way a focus or a swap steps; Monocle draws one window.
        "monocle.set_orientation", "monocle.set_orientation_override",
    ]

    /// Each layout's rule for a window that arrives, read as it does;
    /// the layout's other setters move windows.
    private static let arrivalSettings: Set<String> = [
        "stack.set_new_window_placement",
        "bsp.set_new_window_placement",
        "scroll.set_new_window_placement",
        "scroll.set_new_window",
        "scroll.set_new_window_override",
        "grid.set_new_window_placement",
        "monocle.set_new_window_placement",
        "track.set_new_window",
        "track.set_new_window_position",
    ]

    /// Whether `quietSettingCommand` answers `command`.
    static func isQuietSetting(_ command: String) -> Bool {
        quietSettings.contains(command)
            || arrivalSettings.contains(command)
            || quietPrefixes.contains(where: command.hasPrefix)
    }

    func quietSettingCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case let motion where motion.hasPrefix("animations."):
            return animationsCommand(command, args)
        case let pointer where pointer.hasPrefix("mouse."):
            return mouseCommand(command, args)
        case let marker where marker.hasPrefix("drag."):
            return dragCommand(command, args)
        case let arrival where Self.arrivalSettings.contains(arrival):
            return arrivalSettingCommand(command, args)
        case "monocle.set_orientation", "monocle.set_orientation_override":
            return monocleCommand(command, args)
        case "enable_wake_restore":
            guard let enabled = args.first?.boolValue else {
                return .fail("expected boolean")
            }
            sleepWake.isEnabled = enabled
        case "set_wake_restore_delay":
            guard let ms = args.first?.intValue else {
                return .fail("expected milliseconds")
            }
            sleepWake.restoreDelayMS = max(0, ms)
        case "set_fallback_space":
            // The explicit rehome target (#68): where windows
            // land when a profile switch drops their space. An
            // empty id clears back to the order-derived
            // fallback. Captured into the profile on save.
            guard let raw = args.first?.stringValue else {
                return .fail("expected space id")
            }
            if raw.isEmpty {
                fallbackSpace = nil
                return .ok()
            }
            guard
                state.workspaces[SpaceID(raw)] != nil
            else {
                return .fail("unknown space: \(raw)")
            }
            fallbackSpace = SpaceID(raw)
        case "set_mouse_resize":
            guard let raw = args.first?.stringValue,
                let mode = MouseResizeMode(rawValue: raw)
            else {
                return .expected(MouseResizeMode.self)
            }
            tiler.settings.mouseResize = mode
        case "set_new_space_mode":
            return setNewSpaceMode(args)
        case "set_new_window_placement_override":
            // Read as the next window arrives (`stageArrival`).
            guard let space = args.first?.stringValue else {
                return .fail("expected space id and placement")
            }
            guard let placement = parsePlacement(Array(args.dropFirst()))
            else { return placementError }
            tiler.settings.placementOverride[SpaceID(space)] = placement
        case "maximize.set_follow_focus":
            // Read as a maximize starts; a standing one keeps the
            // value it started with (#3063).
            guard let follows = args.first?.boolValue else {
                return .fail("expected boolean")
            }
            tiler.settings.maximize.followFocus = follows
        default:
            return .fail("unknown command: \(command)")
        }
        return .ok()
    }

    /// The layout's own setter, without the pass after it.
    private func arrivalSettingCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command.prefix(while: { $0 != "." }) {
        case "stack": return stackCommand(command, args)
        case "bsp": return bspCommand(command, args)
        case "scroll": return scrollCommand(command, args)
        case "grid": return gridCommand(command, args)
        case "monocle": return monocleCommand(command, args)
        case "track": return trackCommand(command, args)
        default: return .fail("unknown command: \(command)")
        }
    }
}
