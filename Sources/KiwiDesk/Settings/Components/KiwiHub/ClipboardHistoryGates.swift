import KiwiDeskCore

/// Resolves the Clipboard history card's gates (#4167): `init.lua`
/// owning the config is none, since the history is this Mac's own
/// file.
struct ClipboardHistoryGates {
    let isOn: Bool
    /// `KiwiCore.clipboardSettingsProblem`.
    let problem: ClipboardSettingsFailure?
    /// `KiwiCore.knowsClipboardSettings`: no control for a value
    /// nobody has read.
    let knowsSettings: Bool

    enum InertReason: Hashable, CaseIterable {
        case off
        case settingsUnreadable
    }

    static let resolved: Set<SettingKey> = Set(KiwiHubRowOrder.clipboard)

    func inertReason(for key: SettingKey) -> InertReason? {
        guard Self.resolved.contains(key) else {
            assertionFailure("ClipboardHistoryGates does not own \(key.id)")
            return nil
        }
        guard isOn else { return .off }
        // A clear needs the history alone, not its settings.
        guard key != .clipboard(.clear) else { return nil }
        return problem == nil && knowsSettings ? nil : .settingsUnreadable
    }
}
