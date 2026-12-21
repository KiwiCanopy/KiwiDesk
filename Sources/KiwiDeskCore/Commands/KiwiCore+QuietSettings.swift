import Foundation

/// Setters that move no window (#4003): dispatched outside
/// `layoutCommand`, whose trailer forces an apply pass.
extension KiwiCore {
    func quietSettingCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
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
        default:
            return .fail("unknown command: \(command)")
        }
        return .ok()
    }
}
