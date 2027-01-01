import KiwiDeskCore

/// The Space overview card's edits (#4528): app-wide, written at once
/// and never through the draft (`LiveSettingNote`).
extension SettingsModel {
    func setSpaceOverviewNames(_ on: Bool) {
        guard guiManaged else { return }
        setAppWide { $0.spaceOverviewShowNames = on }
    }

    func setSpaceOverviewScreens(_ screens: SpaceOverviewScreens) {
        guard guiManaged else { return }
        setAppWide { $0.spaceOverviewScreens = screens }
    }

    /// Read where the Mac Checklist is: macOS tells nobody of a change.
    func refreshPicturePermission() {
        let now = core.nextPicturePermissionStep
        if now != picturePermissionStep { picturePermissionStep = now }
    }

    func openPicturePermission() {
        core.openPicturePermission()
        refreshPicturePermission()
    }
}
