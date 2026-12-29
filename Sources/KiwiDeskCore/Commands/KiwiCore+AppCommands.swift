import Foundation

/// The verbs that act on KiwiDesk the app and on none of its windows
/// (#4364): what its menu and the General page do.
extension KiwiCore {
    static func isAppCommand(_ command: String) -> Bool {
        appCommands.contains(command)
    }

    private static let appCommands: Set<String> = [
        "open_settings", "open_whats_new", "check_for_updates",
        exportLogCommand,
    ]

    func appCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "open_settings":
            // The GUI's own window; names no tracked window (#4184).
            uiBridge.onOpenSettings()
            return .ok()
        case "open_whats_new":
            return openWhatsNew(args)
        case "check_for_updates":
            return checkForUpdates()
        case Self.exportLogCommand:
            return runExportLog(args)
        default:
            return .fail("unknown command: \(command)")
        }
    }
}
