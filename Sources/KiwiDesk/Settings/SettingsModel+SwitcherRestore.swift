import KiwiDeskCore

/// Where Restore Defaults leaves KiwiHub's last-app opener (#4096).
extension SettingsModel {
    /// The last-app row's default chord on this page
    /// (`ShortcutRestore.switcher(keptBy:)`).
    var restoredSwitcherChord: SwitcherChord {
        ShortcutRestore.switcher(
            keptBy: config.layers.first { $0.isDefault }?.bindings ?? []
        )
    }
}
