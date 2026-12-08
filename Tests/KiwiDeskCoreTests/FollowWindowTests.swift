import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// #3809: on an ask KiwiDesk made itself, an overlay draws each
/// axis at `min(commanded, observed)` at the commanded origin —
/// `FollowSource.followed`, shared by the tick arm and `syncFrame`'s
/// instant lead — so a refused grow never moves it, a shrink still
/// leads and the #677 pin still outranks the window's size.
@Suite("Overlay follows the window on own asks (#3809)")
@MainActor
struct FollowWindowTests {
    private let tick = CGRect(x: 40, y: 20, width: 1450, height: 985)
    private let window = CGSize(width: 845, height: 985)

    @Test("A refused grow draws the window's size at the tick")
    func refusedGrowFollowsWindow() {
        #expect(
            FollowSource.animationTick.renderFrame(
                reported: tick,
                pin: nil,
                observed: window,
                standIn: nil,
                wsTracked: false,
                animating: true
            ) == CGRect(x: 40, y: 20, width: 845, height: 985)
        )
    }

    @Test("A shrinking axis still leads the window")
    func shrinkLeads() {
        let shrink = CGRect(x: 40, y: 20, width: 600, height: 985)
        #expect(
            FollowSource.animationTick.renderFrame(
                reported: shrink,
                pin: nil,
                observed: window,
                standIn: nil,
                wsTracked: false,
                animating: true
            ) == shrink
        )
    }

    @Test("No observed size leads as asked")
    func leadingAskRidesTheTick() {
        #expect(
            FollowSource.animationTick.renderFrame(
                reported: tick,
                pin: nil,
                observed: nil,
                standIn: nil,
                wsTracked: false,
                animating: true
            ) == tick
        )
    }

    @Test("The #677 pin outranks the window's size per axis")
    func pinOutranksObserved() {
        let frame = FollowSource.animationTick.renderFrame(
            reported: tick,
            pin: SizePin(width: 900),
            observed: CGSize(width: 845, height: 700),
            standIn: nil,
            wsTracked: false,
            animating: true
        )
        #expect(frame == CGRect(x: 40, y: 20, width: 900, height: 700))
    }

    @Test("An echo renders as reported, the clamp untouched")
    func echoIgnoresObserved() {
        #expect(
            FollowSource.axEcho.renderFrame(
                reported: tick,
                pin: nil,
                observed: window,
                standIn: nil,
                wsTracked: false,
                animating: false
            ) == tick
        )
    }

    @Test("The instant lead takes the same clamp")
    func instantLeadFollowsWindow() {
        let spec = CGRect(x: 300, y: 20, width: 845, height: 985)
        #expect(
            FollowSource.syncFrame(
                spec: spec,
                held: nil,
                animating: false,
                commanded: tick,
                observed: spec.size,
                standIn: nil
            ) == CGRect(x: 40, y: 20, width: 845, height: 985)
        )
        #expect(
            FollowSource.syncFrame(
                spec: spec,
                held: nil,
                animating: false,
                commanded: tick,
                observed: nil,
                standIn: nil
            ) == tick
        )
    }

    @Test("An ask carries whether a user made it")
    func askProvenance() {
        var learner = SizeBoundLearner()
        let w = WindowID(1)
        learner.recordAsk(w, size: tick.size, byUser: true)
        #expect(learner.lastAsks[w]?.byUser == true)
        learner.recordAsk(w, size: tick.size)
        #expect(learner.lastAsks[w]?.byUser == false)
        #expect(
            TilingEngine.sameSize(
                tick.size,
                CGSize(width: tick.width + 1, height: tick.height)
            )
        )
        #expect(
            !TilingEngine.sameSize(
                tick.size,
                CGSize(width: tick.width + 2, height: tick.height)
            )
        )
    }

    @Test("A held pass keeps the windows a user resized")
    func heldPassesUnionUserResized() {
        let a = MotionGate.Owed(
            pass: .event,
            sizing: .allSpringSized,
            userResized: [WindowID(1)]
        )
        let b = MotionGate.Owed(
            pass: .event,
            sizing: .mayInstantSize,
            userResized: [WindowID(2)]
        )
        #expect(
            a.merged(with: b).userResized
                == [WindowID(1), WindowID(2)]
        )
        #expect(
            b.merged(with: a).userResized
                == [WindowID(1), WindowID(2)]
        )
    }
}
