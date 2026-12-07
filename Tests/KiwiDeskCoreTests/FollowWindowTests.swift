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
                observed: spec.size
            ) == CGRect(x: 40, y: 20, width: 845, height: 985)
        )
        #expect(
            FollowSource.syncFrame(
                spec: spec,
                held: nil,
                animating: false,
                commanded: tick,
                observed: nil
            ) == tick
        )
    }

    @Test("The ledger follows only its own ask, and never a resize")
    func ledgerFollowsOwnAsk() {
        var ledger = OwnAskLedger()
        let w = WindowID(1)
        ledger.record(w, size: tick.size)
        #expect(ledger.follows(w, commanded: tick.size))
        // Another door's write re-targets the window: it leads.
        #expect(
            !ledger.follows(
                w,
                commanded: CGSize(width: 1500, height: 985)
            )
        )
        ledger.userResizing = true
        ledger.record(w, size: tick.size)
        #expect(!ledger.follows(w, commanded: tick.size))
        ledger.userResizing = false
        ledger.record(w, size: tick.size)
        ledger.forget(w)
        #expect(!ledger.follows(w, commanded: tick.size))
    }
}
