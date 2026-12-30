import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `scroll_gesture.*` and the one resolve home (#1656): with no
/// profile live the verbs write the base, a profile's override
/// outranks it, and the tap is configured with the resolved value.
@Suite("Scroll gesture verbs", .serialized)
@MainActor
struct ScrollGestureVerbTests {
    private func tapChords(_ core: KiwiCore) -> ScrollGestureSettings {
        core.mouse.scroll.settings
    }

    @Test("Natural scrolling is a boolean or \"system\" on the base")
    func naturalScrolling() {
        let core = makeTestCore()
        #expect(
            core.execute(
                "scroll_gesture.set_natural_scrolling",
                args: [.bool(false)]
            ).isSuccess
        )
        #expect(!tapChords(core).naturalTrackpad)
        #expect(!tapChords(core).naturalMouse)
        #expect(
            core.execute(
                "scroll_gesture.set_natural_scrolling",
                args: [.bool(true), .string("mouse")]
            ).isSuccess
        )
        #expect(!tapChords(core).naturalTrackpad)
        #expect(tapChords(core).naturalMouse)
        #expect(
            core.execute(
                "scroll_gesture.set_natural_scrolling",
                args: [.string("system"), .string("trackpad")]
            ).isSuccess
        )
        #expect(core.mouse.scroll.base.naturalTrackpad == .system)
        #expect(
            !core.execute(
                "scroll_gesture.set_natural_scrolling",
                args: [.string("no")]
            ).isSuccess
        )
        #expect(
            !core.execute(
                "scroll_gesture.set_natural_scrolling",
                args: [.bool(true), .string("pen")]
            ).isSuccess
        )
    }

    @Test("gesture.bind refuses a click or hover_move on a drag's keys")
    func bindRefusesAShadowedRow() {
        let core = makeTestCore()
        let hover = core.execute(
            "gesture.bind",
            args: [
                .string("hover_move"), .string("control+option"),
                .string("move"),
            ]
        )
        #expect(!hover.isSuccess)
        #expect(
            core.mouse.gestures.base[KeyLayer.defaultName][
                GestureKey(.hoverMove, [.control, .option])
            ]
                == nil
        )
        let free = core.execute(
            "gesture.bind",
            args: [
                .string("hover_move"), .string("option+command"),
                .string("move"),
            ]
        )
        #expect(free.isSuccess)
        #expect(
            core.mouse.pointer.grabSettings.grabs.contains(
                ModifierDragBinding(
                    .move,
                    chord: [.option, .command],
                    start: .hover
                )
            )
        )
    }

    /// Right, right, up in one movement (#1873 ▸ Ruling
    /// 2026-11-15): each step takes the axis its travel leads.
    @Test("a long swipe's later step takes the axis its travel leads")
    func familyStepRedecidesTheAxis() {
        var meter = ScrollStepMeter(
            longSwipes: true,
            length: 60 / ScrollStepMeter.pointsPerMM
        )
        func event(
            _ kind: ScrollGestureEvent.Kind,
            dx: CGFloat = 0,
            dy: CGFloat = 0
        ) -> ScrollGestureEvent {
            ScrollGestureEvent(
                chord: [.control, .option],
                kind: kind,
                input: .trackpad,
                delta: CGVector(dx: dx, dy: dy),
                momentum: false,
                location: .zero,
                time: 0
            )
        }
        #expect(KiwiCore.familyStep(&meter, event(.began)) == nil)
        let first = KiwiCore.familyStep(&meter, event(.changed, dx: 30))
        #expect(first?.0 == 1 && first?.1 == .right)
        let next = KiwiCore.familyStep(&meter, event(.changed, dx: 60))
        #expect(next?.0 == 1 && next?.1 == .right)
        // Mostly upward travel, a little sideways drift beside it.
        let up = KiwiCore.familyStep(
            &meter,
            event(.changed, dx: 5, dy: -70)
        )
        #expect(up?.0 == 1 && up?.1 == .up)
        #expect(meter.firedHorizontal == false)
    }

    @Test("a family steps along the axis the latch fired on")
    func familyStepNamesTheLatchedAxis() {
        var meter = ScrollStepMeter(
            longSwipes: false,
            length: 60 / ScrollStepMeter.pointsPerMM
        )
        func event(dx: CGFloat, dy: CGFloat) -> ScrollGestureEvent {
            ScrollGestureEvent(
                chord: [.control, .option],
                kind: .changed,
                input: .trackpad,
                delta: CGVector(dx: dx, dy: dy),
                momentum: false,
                location: .zero,
                time: 0
            )
        }
        var began = event(dx: 0, dy: 0)
        began.kind = .began
        _ = KiwiCore.familyStep(&meter, began)
        #expect(KiwiCore.familyStep(&meter, event(dx: 20, dy: 0)) == nil)
        // Fires on the travel's axis, its own frame mostly vertical.
        let fired = KiwiCore.familyStep(&meter, event(dx: 10, dy: 15))
        #expect(meter.firedHorizontal == true)
        #expect(fired?.1 == .right)
    }

    @Test("a split's arm fires the hand's way when Natural is off")
    func latchReadsTheHand() {
        var latch = GestureMotionLatch()
        var event = ScrollGestureEvent(
            chord: [.control, .option],
            kind: .changed,
            input: .wheel,
            delta: CGVector(dx: 0, dy: -5),
            momentum: false,
            location: .zero,
            time: 0
        )
        event.reversed = true
        #expect(latch.feed(event) == .down)
    }

    @Test("gesture.bind refuses a drag over a live hover_move")
    func dragRefusedOverHover() {
        let core = makeTestCore()
        let keys: [JSONValue] = [.string("option+command")]
        #expect(
            core.execute(
                "gesture.bind",
                args: [.string("hover_move")] + keys + [.string("move")]
            ).isSuccess
        )
        #expect(
            !core.execute(
                "gesture.bind",
                args: [.string("drag")] + keys + [.string("resize")]
            ).isSuccess
        )
    }
}
