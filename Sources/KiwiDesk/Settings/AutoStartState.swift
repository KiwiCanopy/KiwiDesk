import KiwiDeskCore

/// The General page's auto-start row: the live status and where its
/// read and write stand (#678, #4010), published as
/// `SettingsModel.autoStart`.
struct AutoStartState {
    /// Live auto-start status, refreshed before first paint (#678).
    var status = AutoStartStatus(
        level: .atLogin,
        unavailable: nil,
        requiresApproval: false
    )
    /// False until initial async read lands; controls pending state.
    var loaded = false
    /// Write in flight; disables driving auto-start rows.
    var busy = false
    /// Last adopted OS auto-start level for live-apply confirmation.
    var applied: AutoStartLevel?

    /// True while initial status read or a write is in flight.
    var loading: Bool { !loaded || busy }
}
