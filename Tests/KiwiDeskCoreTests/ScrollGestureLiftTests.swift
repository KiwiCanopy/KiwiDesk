import CoreGraphics
import Testing
import os

@testable import KiwiDeskCore

/// When the fingers leave the pad, and when the tap loses them
/// (#4515).
@Suite("Scroll gesture lift (#4515)")
struct ScrollGestureLiftTests {
    private static let pan: ScrollChord = [.control, .option]

    private func router() -> ScrollGestureRouter {
        var router = ScrollGestureRouter()
        router.chords = [Self.pan]
        return router
    }

    private func sample(
        _ chord: ScrollChord,
        dy: Double = 0,
        _ phase: ScrollSample.Phase = .none,
        momentum: ScrollSample.Momentum = .none
    ) -> ScrollSample {
        ScrollSample(
            chord: chord,
            delta: CGVector(dx: 0, dy: dy),
            phase: phase,
            momentum: momentum
        )
    }

    @Test("a lift is told at once, once, ahead of the momentum")
    func liftIsTold() {
        var router = router()
        _ = router.route(sample(Self.pan, dy: 5, .began), now: 0)
        let lift = router.route(sample([], .ended), now: 0.1)
        #expect(lift.consume && lift.events.map(\.kind) == [.lifted])
        #expect(lift.events.first?.delta == .zero)
        #expect(lift.events.first?.time == 0.1)
        let glide = router.route(
            sample([], dy: 3, momentum: .changed),
            now: 0.11
        )
        #expect(glide.events.map(\.kind) == [.changed])
        // A touch that never moved began nothing to lift.
        var still = self.router()
        _ = still.route(sample(Self.pan, .mayBegin), now: 0)
        #expect(still.route(sample([], .ended), now: 1).events.isEmpty)
    }

    @Test("an interrupted tap ends its gesture with no lift")
    func interruptEnds() {
        var router = router()
        #expect(router.interrupt(now: 0).isEmpty)
        _ = router.route(sample(Self.pan, dy: 5, .began), now: 0)
        #expect(router.interrupt(now: 1).map(\.kind) == [.ended])
        let after = router.route(sample([], dy: 5, .changed), now: 2)
        #expect(!after.consume)
    }

    @Test("the tap macOS switched off ends the gesture it held")
    func disabledTapInterrupts() throws {
        let heard = OSAllocatedUnfairLock<[ScrollGestureEvent.Kind]>(
            initialState: [])
        let tap = ScrollGestureTap(hyper: HyperHold()) { events in
            heard.withLock { $0 += events.map(\.kind) }
        }
        tap.setChords([Self.pan])
        let event = try #require(
            CGEvent(
                scrollWheelEvent2Source: nil,
                units: .pixel,
                wheelCount: 1,
                wheel1: 3,
                wheel2: 0,
                wheel3: 0
            )
        )
        event.flags = [.maskControl, .maskAlternate]
        _ = tap.handle(.scrollWheel, event)
        #expect(heard.withLock { $0.last } != .ended)
        _ = tap.handle(.tapDisabledByTimeout, event)
        #expect(heard.withLock { $0.last } == .ended)
    }
}
