import KiwiDeskCore

extension AppDelegate {
    /// Core's one settings hook, which reaches every reader through
    /// `settingsReadersChanged` (#2604).
    func wireSettingsReaders() {
        core.onSettingsChange = { [weak self] in
            self?.settingsReadersChanged($0)
        }
    }

    /// Core's one hook for a Desktop switch's reads, handed to every
    /// panel that draws the Spaces (#4528).
    func wireDesktopReaders() {
        core.onDesktopsRead = { [weak self] in
            self?.jumpPanel?.desktopsRead()
            self?.spaceOverview?.desktopsRead()
        }
    }

    /// Every GUI surface that stays up over the live settings and
    /// draws them. A new reader joins here, never a second
    /// assignment of the hook.
    func settingsReadersChanged(_ settings: TilingSettings) {
        jumpPanel?.settingsChanged(settings)
        lookPicker?.settingsChanged(settings)
        spaceOverview?.settingsChanged()
        dashboardIfCreated?.liveSettingsChanged()
    }
}
