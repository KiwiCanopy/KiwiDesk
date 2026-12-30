import KiwiDeskCore

/// The Desktop overview card's edits (#4460): app-wide, written at
/// once and never through the draft (`LiveSettingNote`).
extension SettingsModel {
    func isSpacePartOn(_ part: KiwiHubSpacePart) -> Bool {
        appWide.kiwiHubSpaceParts.shown.contains(part)
    }

    func setSpacePart(_ part: KiwiHubSpacePart, on: Bool) {
        guard guiManaged else { return }
        var shown = appWide.kiwiHubSpaceParts.shown
        if on { shown.insert(part) } else { shown.remove(part) }
        setAppWide { $0.kiwiHubSpaceParts.set(shown) }
    }
}
