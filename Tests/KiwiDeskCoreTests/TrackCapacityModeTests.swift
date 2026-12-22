import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Space's fill-then-spill capacity is Track's, whatever the
/// Space draws as now (#4017): the track-entry seed reads it
/// before `setMode` flips the mode, and the spawn mirror reads it
/// on a Track Space whose tiling is off. Both pack the windows a
/// Track layout will draw, so neither may take the departing
/// layout's floor nor Floating's.
@Suite("Track capacity reads Track (#4017)", .serialized)
@MainActor
struct TrackCapacityModeTests {
    /// 1400 tall, Track's default vertical axis: a 1000 floor fits
    /// one track, Track's 300 floor several.
    private func makeCore() -> KiwiCore {
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 800, height: 1400)
        }
        var sizes = MinWindowSizes(all: .square(1000))
        sizes[.track] = .square(300)
        core.tiler.settings.minWindowSizes = sizes
        return core
    }

    private func space(_ core: KiwiCore, _ mode: LayoutMode) throws
        -> Space
    {
        let id = try #require(core.state.workspaces.activeSpace)
        core.state.workspaces.withSpace(id) { $0.mode = mode }
        return try #require(core.state.workspaces[id])
    }

    @Test(
        "a Space entering Track packs on Track's floor",
        .enabled(if: NSScreen.main != nil)
    )
    func seedReadsTrackFloor() throws {
        let core = makeCore()
        let bsp = try space(core, .bsp)
        let track = try space(core, .track)
        let entering = core.tiler.trackCapacity(
            for: bsp,
            state: core.state
        )
        let drawn = core.tiler.trackCapacity(
            for: track,
            state: core.state
        )
        #expect(drawn > 1)
        #expect(entering == drawn)
    }

    @Test(
        "a Track Space with tiling off keeps Track's capacity",
        .enabled(if: NSScreen.main != nil)
    )
    func tilingOffReadsTrack() throws {
        let core = makeCore()
        let track = try space(core, .track)
        let on = core.tiler.trackCapacity(for: track, state: core.state)
        core.state.setTiling(false, for: track.id)
        let off = core.tiler.trackCapacity(for: track, state: core.state)
        #expect(on > 1)
        #expect(off == on)
    }
}
