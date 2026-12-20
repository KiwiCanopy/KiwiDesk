import KiwiDeskCore

/// Where Restore Defaults leaves KiwiHub's last-app opener (#4096).
extension SettingsModel {
    /// The chord that counts as the last-app row's default: ⌘⇥ while
    /// the page's row is on it and no other action is, else the
    /// seed's own. Read from the row, never from setup's answer.
    var restoredSwitcherChord: SwitcherChord {
        let rows =
            config.layers.first { $0.isDefault }?.bindings ?? []
        let holders = rows.filter {
            SwitcherChord(combo: $0.combo) == .commandTab
        }
        guard !holders.isEmpty,
            holders.allSatisfy({ $0.lua == KiwiHubSide.lastAppLua })
        else { return .seeded }
        return .commandTab
    }
}
