import KiwiDeskCore

extension AppDelegate {
    /// The Space overview and Core's hooks it alone reads (#4528);
    /// the shared ones are `wireDesktopReaders` and
    /// `settingsReadersChanged`.
    func wireSpaceOverview() {
        let overview = SpaceOverviewController(core: core)
        spaceOverview = overview
        core.uiBridge.onSpaceOverviewShow = { [weak overview] in
            overview?.toggle()
        }
        core.onRetile = { [weak overview] in overview?.oweRead() }
        core.sleepWake.onScreensRest = { [weak overview] in
            overview?.closeAtOnce()
        }
    }
}
