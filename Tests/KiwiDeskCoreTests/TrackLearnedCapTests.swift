import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// Track's automatic count reads `min_window_size` alone (#3808):
/// an app's learned minimum plates its cell and never removes a
/// track, which #1355's learned count did. The display is pinned
/// (#531), and so is `min_window_size`, which every expectation
/// below reasons from (#660).
@Suite("Track automatic cap reads min_window_size (#3808)")
struct TrackLearnedCapTests {
    private let w1 = WindowID(1)
    private let w2 = WindowID(2)
    private let w3 = WindowID(3)

    /// 1000×800 with 10 pt gaps: a 980 pt cross span for vertical
    /// tracks (780 for horizontal), three tracks at the 300 pt
    /// floor fitting side by side (three own-track markers).
    private func makeContext() -> LayoutContext {
        var context = LayoutContext(
            bounds: CGRect(x: 0, y: 0, width: 1000, height: 800),
            gaps: .uniform(10)
        )
        context.minWindowSize = 300
        context.trackBreaks = [w2, w3]
        // The defaults every expectation reasons from (#660).
        context.track.axis = .vertical
        context.track.autoTracks = true
        return context
    }

    /// A corroborated floor at `span`: two distinct asks answered
    /// above themselves with one span (#933).
    private func floor(_ span: CGFloat) -> [EffectiveSizeBound.Axis] {
        [
            .init(asked: 250, answered: span),
            .init(asked: 200, answered: span),
        ]
    }

    @Test("Nothing learned answers the plain fit")
    func nothingLearnedIsFitCap() {
        let context = makeContext()
        let plain = TrackLayout.fitCap(
            crossSpan: context.usable.width,
            minSize: 300,
            gap: 10
        )
        #expect(plain == 3)
        #expect(
            TrackLayout.geometricCap(
                for: context,
                of: [w1, w2, w3]
            ) == 3
        )
    }

    @Test("A corroborated floor leaves the automatic cap")
    func learnedFloorKeepsTheCap() {
        var context = makeContext()
        // A 600 pt floor would have cut the count to two.
        context.sizeBounds = [
            w1: EffectiveSizeBound(width: floor(600))
        ]
        #expect(
            TrackLayout.geometricCap(
                for: context,
                of: [w1, w2, w3]
            ) == 3
        )
    }

    @Test("A fixed limit stays the user's number")
    func fixedLimitIgnoresLearnedFloors() {
        var context = makeContext()
        context.track.autoTracks = false
        context.track.limit = 3
        context.sizeBounds = [
            w1: EffectiveSizeBound(width: floor(600))
        ]
        #expect(
            TrackLayout.geometricCap(
                for: context,
                of: [w1, w2, w3]
            ) == 3
        )
    }

    @Test("Horizontal tracks count the height, and no learned floor")
    func horizontalTracksReadHeight() {
        var context = makeContext()
        context.track.axis = .horizontal
        // 780 pt cross span: two 300 pt rows fit (610), three do
        // not (920).
        #expect(
            TrackLayout.geometricCap(
                for: context,
                of: [w1, w2, w3]
            ) == 2
        )
        context.sizeBounds = [
            w1: EffectiveSizeBound(width: floor(600))
        ]
        #expect(
            TrackLayout.geometricCap(
                for: context,
                of: [w1, w2, w3]
            ) == 2
        )
        context.sizeBounds = [
            w1: EffectiveSizeBound(height: floor(600))
        ]
        // A height floor leaves the rows too.
        #expect(
            TrackLayout.geometricCap(
                for: context,
                of: [w1, w2, w3]
            ) == 2
        )
    }

    @Test("The render keeps a track per window beside a floor")
    func renderKeepsTheTracks() throws {
        var context = makeContext()
        context.sizeBounds = [
            w1: EffectiveSizeBound(width: floor(600))
        ]
        let frames = TrackLayout().calculateGeometry(
            for: [w1, w2, w3],
            in: context
        )
        let f1 = try #require(frames[w1])
        let f2 = try #require(frames[w2])
        let f3 = try #require(frames[w3])
        // Three tracks: no window folds into another's column.
        #expect(f1.minX != f2.minX)
        #expect(f2.minX != f3.minX)
    }
}
