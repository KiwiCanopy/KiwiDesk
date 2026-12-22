import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A write ending in an edge band is several steps: a move, a size
/// ahead, then the frame (#4224). A raw echo can be read back between
/// any two of them, or after the last, so it answers nothing for such
/// an ask, and the settle probe is owed instead.
@Suite(
    "Only a settled read answers an edge-band ask (#4224)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct EdgeBandEchoTests {
    private let w = WindowID(1)
    private let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)

    @MainActor
    private final class Calls {
        var writes = 0
        var probes = 0
    }

    private func makeCore(
        separateSpaces: Bool = false,
        calls: Calls = Calls()
    ) -> KiwiCore {
        let core = makeTestCore()
        core.tiler.visibleBounds = { [screen] _ in screen }
        core.tiler.allScreenFrames = { [screen] in
            [screen, screen.offsetBy(dx: 1000, dy: 400)]
        }
        core.tiler.applier.separateSpaces = { separateSpaces }
        core.tiler.animation.isEnabled = false
        core.tiler.animation.apply = { _, _, _ in calls.writes += 1 }
        core.tiler.echoGraceOverride = { _ in true }
        core.drag.isMousePressed = { false }
        core.sizeBoundProbes.schedule = { _, _ in calls.probes += 1 }
        core.state.workspaces.setMode(SpaceID(1), .monocle)
        core.state.apply(
            .windowCreated(ManagedWindow(id: w, pid: 1, appName: "App"))
        )
        core.retile()
        calls.writes = 0
        calls.probes = 0
        return core
    }

    private func slot(_ core: KiwiCore) throws -> CGRect {
        try #require(core.tiler.calculatedFrames(state: core.state)[w])
    }

    enum Echo: String, CaseIterable { case resized, moved }

    private func send(_ echo: Echo, _ frame: CGRect, to core: KiwiCore) {
        switch echo {
        case .resized: core.handle(.windowResized(w, frame))
        case .moved: core.handle(.windowMoved(w, frame))
        }
    }

    /// Where a write shrinking to `slot` can be read back.
    enum Step: String, CaseIterable {
        case movedOldSize, sizedAhead, narrowedAhead, placedOldSize

        func frame(toward slot: CGRect, on screen: CGRect) -> CGRect {
            let old = CGSize(width: slot.width + 6, height: slot.height + 6)
            switch self {
            case .movedOldSize:
                return CGRect(origin: screen.origin, size: old)
            case .sizedAhead:
                var frame = slot
                frame.size.height =
                    screen.maxY - EdgeBandWrite.band - slot.minY
                return frame
            case .narrowedAhead:
                var frame = slot
                frame.size.width =
                    screen.maxX - EdgeBandWrite.band - slot.minX
                return frame
            case .placedOldSize:
                return CGRect(origin: slot.origin, size: old)
            }
        }
    }

    @Test(
        "A raw echo of any step seeds nothing and owes one read",
        arguments: Echo.allCases,
        Step.allCases
    )
    func stepTeachesNothing(echo: Echo, step: Step) throws {
        let calls = Calls()
        let core = makeCore(calls: calls)
        let slot = try slot(core)
        send(echo, step.frame(toward: slot, on: screen), to: core)
        #expect(core.tiler.candidateSizeBound(for: w) == nil)
        #expect(core.tiler.sizeBound(for: w) == nil)
        #expect(calls.writes == 0)
        #expect(calls.probes == 1)
    }

    /// A length a point over the ask reads as complied, so the size
    /// ahead that follows must not read as the app revoking it.
    @Test("A step after a near-asked size is no revocation")
    func stepAfterNearSizeIsNoRevocation() throws {
        let core = makeCore()
        let slot = try slot(core)
        var near = slot
        near.size.height += 1.5
        send(.moved, near, to: core)
        #expect(
            core.tiler.boundLearner.lastAsks[w]?.echoCompliedHeight == true
        )
        send(
            .resized,
            Step.sizedAhead.frame(toward: slot, on: screen),
            to: core
        )
        #expect(core.tiler.sizeBound(for: w) == nil)
    }

    /// #1049's comply-then-snap-back pair, one settled read later.
    @Test("A snap back is learned at the settled read")
    func snapBackWaitsForTheSettledRead() throws {
        let calls = Calls()
        let core = makeCore(calls: calls)
        let slot = try slot(core)
        var snapped = slot
        snapped.size.height -= 100
        send(.resized, slot, to: core)
        #expect(calls.probes == 0)
        send(.resized, snapped, to: core)
        #expect(calls.probes == 1)
        #expect(core.tiler.sizeBound(for: w) == nil)
        core.observeSizeAnswer(w, size: snapped.size, channel: .settleProbe)
        #expect(core.tiler.sizeBound(for: w) != nil)
    }

    @Test("A settled read off the ask still seeds")
    func settledReadAnswers() throws {
        let core = makeCore()
        var short = try slot(core)
        short.size.height -= 100
        core.observeSizeAnswer(w, size: short.size, channel: .settleProbe)
        #expect(core.tiler.candidateSizeBound(for: w) != nil)
    }

    /// A re-issuing pass schedules no probe of its own (#2187), so
    /// the echo is what owes it.
    @Test("A re-issued ask owes the read from its echo")
    func reissuedAskOwesTheRead() throws {
        let calls = Calls()
        let core = makeCore(calls: calls)
        core.tiler.animation.isEnabled = true
        core.tiler.animation.reduceMotion = { true }
        var short = try slot(core)
        short.size.height -= 100
        core.state.apply(.windowResized(w, short))
        core.retile(pass: .reissue)
        #expect(calls.probes == 0)
        send(.resized, short, to: core)
        #expect(calls.probes == 1)
        // The control: an ordinary pass schedules its own.
        calls.probes = 0
        core.tiler.clearInstantTarget(w)
        core.retile()
        #expect(calls.probes == 1)
    }

    /// The flag is the issued frame's: a corroboration probe (#1439)
    /// asks shorter than its slot, here clear of the band.
    @Test("The issued frame decides, not the slot")
    func issuedFrameDecides() throws {
        let core = makeCore()
        let full = try slot(core)
        // The slot ends just inside the bottom band, clear of the right.
        let line = screen.maxY - EdgeBandWrite.band
        let region = CGRect(
            x: 0,
            y: 0,
            width: screen.width - 100,
            height: screen.height - (full.maxY - (line + 6))
        )
        core.tiler.visibleBounds = { _ in region }
        core.retile()
        #expect(core.tiler.boundLearner.lastAsks[w]?.endsInBand == true)
        var tall = try slot(core)
        tall.size.height += 100
        for _ in 0..<2 {
            core.observeSizeAnswer(w, size: tall.size, channel: .settleProbe)
        }
        #expect(core.tiler.sizeBound(for: w) != nil)
        let ask = try #require(core.tiler.boundLearner.lastAsks[w])
        #expect(try ask.size.height < slot(core).height)
        #expect(!ask.endsInBand)
    }

    /// With separate Spaces no edge refuses, so a raw echo seeds as
    /// it always did.
    @Test("An ask no edge refuses hears its raw echoes")
    func askOffTheBandSeeds() throws {
        let banded = makeCore()
        #expect(banded.tiler.boundLearner.lastAsks[w]?.endsInBand == true)
        let core = makeCore(separateSpaces: true)
        #expect(core.tiler.boundLearner.lastAsks[w]?.endsInBand == false)
        var short = try slot(core)
        short.size.height -= 100
        send(.resized, short, to: core)
        #expect(core.tiler.candidateSizeBound(for: w) != nil)
    }
}
