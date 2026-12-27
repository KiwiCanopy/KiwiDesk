import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Track Space with tiling off keeps the columns it will draw
/// again (#4340): the heal, the swap and the step read Track's
/// minimum, not the Floating one it is placed under meanwhile.
@Suite("Track columns with tiling off (#4340)", .serialized)
@MainActor
struct TrackTilingOffTests {
    /// `count` own-track windows on a pinned 1500×800 display,
    /// Track's minimum 300 and Floating's 600.
    private func makeCore(_ count: Int) throws -> (KiwiCore, SpaceID) {
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1500, height: 800)
        }
        var sizes = MinWindowSizes(all: .square(300))
        sizes[.floating] = .square(600)
        core.tiler.settings.minWindowSizes = sizes
        for id in 1...count {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(UInt32(id)),
                        pid: pid_t(id),
                        appName: "App\(id)"
                    )
                )
            )
        }
        let space = try #require(
            core.state.workspaces.space(of: WindowID(1))
        )
        core.execute("track.set_new_window", args: [.string("own_track")])
        core.execute(
            "set_mode",
            args: [.string(space.raw), .string("track")]
        )
        core.state.workspaces.withSpace(space) {
            $0.trackBreaks = Set($0.windows)
        }
        return (core, space)
    }

    /// Teaches `window` a minimum width of 350.
    private func teachMinimum(_ core: KiwiCore, _ window: WindowID) {
        for asked in [CGFloat(200), 250] {
            for _ in 0..<2 {
                core.tiler.boundLearner.recordAsk(
                    window,
                    size: CGSize(width: asked, height: 700)
                )
                core.tiler.boundLearner.observe(
                    window,
                    currentSize: CGSize(width: 350, height: 700),
                    settledRead: true
                )
            }
        }
        #expect(core.tiler.sizeBound(for: window)?.minWidth == 350)
    }

    @Test(
        "turning tiling off leaves the column widths",
        .enabled(if: NSScreen.main != nil)
    )
    func widthsStay() throws {
        let (core, space) = try makeCore(2)
        let weights = [WindowID(1): 1.4, WindowID(2): 0.6]
        core.state.workspaces.withSpace(space) { $0.trackWeights = weights }
        teachMinimum(core, WindowID(1))
        core.retile()
        try #require(core.state.workspaces[space]?.trackWeights == weights)
        core.execute("set_tiling", args: [.bool(false)])
        try #require(core.state.isTilingOff(space))
        #expect(core.state.workspaces[space]?.trackWeights == weights)
    }

    /// Three 500 columns fit Track's 300, and fold under 600.
    @Test(
        "a swap from the last column is not refused",
        .enabled(if: NSScreen.main != nil)
    )
    func swapReadsTrack() throws {
        let (core, space) = try makeCore(3)
        core.state.workspaces.focus(WindowID(3), in: space)
        core.execute("set_tiling", args: [.bool(false)])
        #expect(
            core.execute("track.swap", args: [.string("prev")]).isSuccess
        )
        #expect(
            core.state.workspaces[space]?.windows
                == [WindowID(1), WindowID(3), WindowID(2)]
        )
    }

    /// Under 600 the last two columns fold into one, and a step
    /// down would walk from 2 to 3 beside it.
    @Test(
        "a step down leaves the next column alone",
        .enabled(if: NSScreen.main != nil)
    )
    func stepReadsTrack() throws {
        let (core, space) = try makeCore(3)
        core.state.workspaces.focus(WindowID(2), in: space)
        core.execute("set_tiling", args: [.bool(false)])
        let response = core.trackStep(
            .down,
            space: try #require(core.state.workspaces[space]),
            focused: WindowID(2),
            swapping: false,
            warp: false,
            wraps: false,
            skip: { _ in false }
        )
        #expect(response == nil)
        #expect(core.state.workspaces[space]?.focused == WindowID(2))
    }
}
