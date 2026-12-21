import Foundation

/// `reset_all_settings` and `discard_saved_arrangement` (#4186):
/// Settings' two resets from the command line. CLI only
/// (`cliOnly`) — an `init.lua` calling either would reset on every
/// load — and destructive, so `kiwidesk mcp` reaches them only
/// through `run_destructive`. No confirm flag: the caller confirms.
extension KiwiCore {
    nonisolated public static let resetAllSettingsCommand =
        "reset_all_settings"
    nonisolated public static let discardSavedArrangementCommand =
        "discard_saved_arrangement"

    func runResetAllSettings() -> CommandResponse {
        let cleared = resetAllSettings(trash: sync.trash)
        onSetupReplaced()
        return cleared
            ? .ok()
            : .fail(Self.resetLeftConfigMessage)
    }

    func runDiscardSavedArrangement() -> CommandResponse {
        discardSavedArrangement()
        return .ok()
    }
}
