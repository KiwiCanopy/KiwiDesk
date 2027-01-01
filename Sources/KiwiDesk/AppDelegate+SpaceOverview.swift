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
        // A swipe that ends one of the two opens nothing.
        core.mouse.gestures.closeSpaceOverview = { [weak overview] in
            guard let overview, overview.isOpen else { return false }
            overview.close()
            return true
        }
        core.mouse.gestures.closeKiwiHub = { [weak self] in
            guard let hub = self?.jumpPanel, hub.isUp else { return false }
            hub.close()
            return true
        }
        core.onRetile = { [weak overview] in overview?.oweRead() }
        core.onTitleChange = { [weak overview] in overview?.titleChanged() }
        core.onWindowResize = { [weak overview] in overview?.windowResized() }
        core.sleepWake.onScreensRest = { [weak overview] in
            overview?.closeAtOnce()
        }
    }
}
