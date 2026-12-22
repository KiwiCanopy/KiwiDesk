import AppKit

extension TilingEngine {
    /// The fill-then-spill capacity (#437) of every track-mode
    /// space, keyed by id: how many windows its focused track
    /// holds before a spawn spills into a new track. It is
    /// geometry-derived (the space's display, `min_window_size`,
    /// inner gap, axis), so it lives here and is mirrored into the
    /// pure `StateCoordinator` before each window creation (#4017)
    /// — spawn then reads
    /// a plain Int and no geometry leaks into the state core. Empty
    /// (skipped) when no space is in track mode, the common case.
    func trackCapacities(
        state: StateCoordinator
    ) -> [SpaceID: Int] {
        var caps: [SpaceID: Int] = [:]
        for space in state.workspaces.allSpaces
        where space.mode == .track {
            caps[space.id] = trackCapacity(for: space, state: state)
        }
        return caps
    }

    /// One space's fill-then-spill capacity, laid out on its own
    /// display (multi-monitor), for the spawn mirror and the
    /// track-entry seed (#437). Laid out as Track whatever the
    /// Space draws now (#4017): the seed reads it before the mode
    /// flips, and a Track Space with tiling off keeps the tracks
    /// it will draw, so neither the departing layout's floor nor
    /// `layoutInput`'s Floating stand-in may decide it.
    func trackCapacity(
        for space: Space,
        state: StateCoordinator
    ) -> Int {
        // No display → unbounded: never spill, join and pile.
        guard let screen = Self.screen(for: space.id, in: state)
        else { return .max }
        var track = space
        track.mode = .track
        let context = settings.context(
            bounds: layoutBounds(on: screen, for: track),
            space: track,
            sticky: [],
            session: sessionRatios(space.id),
            stackFlip: stackFlip(space.id)
        )
        return TrackLayout.trackCapacity(for: context)
    }
}
