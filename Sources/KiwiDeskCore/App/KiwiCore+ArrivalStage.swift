import Foundation

/// What the create fold reads about an arrival, mirrored into the
/// pure state core ahead of `state.apply` (#4017, V1-7): the
/// settings and geometry it may not read itself. Staged for a
/// `.windowCreated` alone, its one consumer.
extension KiwiCore {
    func stageArrival(for window: ManagedWindow) {
        // The spawn rules and Track's parameters, as configured.
        state.spawnPlacements = Dictionary(
            uniqueKeysWithValues: TilingSettings.spawnPlacementPaths.map {
                ($0.0, tiler.settings[keyPath: $0.1])
            }
        )
        state.spawnOverride = tiler.settings.placementOverride
        state.trackParams = tiler.settings.track
        state.scrollingParams = tiler.settings.scrolling
        // Fill-then-spill needs each track space's capacity (#437),
        // which is display geometry, so a `focused_track` spawn
        // reads a plain Int and the state core stays geometry-free.
        state.trackCapacities = tiler.trackCapacities(state: state)
        // The screen the arriving window physically sits on (#1010,
        // #3052): the fold prefers the space THAT display shows
        // over the one the window remembered on another screen, and
        // resolving a frame to a screen needs `NSScreen` plus the
        // AX/AppKit y-flip, neither of which the pure state core
        // may read (§2.6). `screen(containing:)` owns the flip.
        let arrival = arrivalFrame(of: window)
        state.arrivalDisplay =
            TilingEngine.screen(containing: arrival)?.kiwiDisplayID
        state.arrivalPlacement = areaPlacement(holding: arrival)
        // The Desktop return's owed focus, mirrored (#1207).
        state.returningFocus = desktopMemory.returnFocus.owed()
        // How it may take the focus (#3122, #3152), likewise.
        state.arrivalFocus = arrivalFocus(of: window)
        claimCrossSessionArrival(window)  // #1385
    }
}
