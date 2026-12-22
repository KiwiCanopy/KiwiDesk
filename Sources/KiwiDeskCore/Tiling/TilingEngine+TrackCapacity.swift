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
    /// it will draw, so it asks the render's input as Track,
    /// never as the Space is placed now.
    func trackCapacity(
        for space: Space,
        state: StateCoordinator
    ) -> Int {
        // No display → unbounded: never spill, join and pile.
        guard let screen = Self.screen(for: space.id, in: state)
        else { return .max }
        let input = layoutInput(
            state: state,
            space: space,
            screen: screen,
            mode: .track
        )
        return TrackLayout.trackCapacity(for: input.context)
    }
}
