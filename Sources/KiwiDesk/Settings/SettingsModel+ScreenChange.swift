import KiwiDeskCore

/// A screen change under an open Settings window. A draft's pins
/// are one screen count's, read at its last `reload`; under a new
/// count they would read as that count's, every pinned Space
/// "waiting for a screen".
extension SettingsModel {
    /// Core's `monitor_change`: a clean draft re-reads its target,
    /// an edited one keeps its edits, its moved pins left waiting.
    func screensSettled() {
        guard isDirty else { return reload() }
        refreshProfiles()
    }
}
