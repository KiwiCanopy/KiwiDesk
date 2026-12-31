import AppKit
import Testing

@testable import KiwiDeskCore

/// A frame a hand moves (#4515): held, moved, let go.
@Suite("Held window frames (#4515)", .serialized)
@MainActor
struct AnimationHoldTests {
    private static let start = CGRect(x: 0, y: 0, width: 100, height: 80)

    @Test("A held frame never steps, settles or ages")
    func heldStands() {
        var frame = FrameAnimation(
            from: Self.start,
            to: Self.start.offsetBy(dx: 500, dy: 0),
            spring: Spring()
        )
        _ = frame.step(dt: 1.0 / 60)
        let drawn = frame.frame
        frame.hold()
        let age = frame.age
        for _ in 0..<2000 {
            let settled = frame.step(dt: 1.0 / 30)
            #expect(!settled)
        }
        #expect(frame.frame.origin == drawn.origin)
        #expect(frame.age == age && !frame.isOverdue)
        frame.moveHeld(to: CGPoint(x: 7, y: 3))
        #expect(frame.targetFrame.origin == CGPoint(x: 7, y: 3))
    }

    @Test("A frame caught while it resizes takes its size at once")
    func caughtSize() {
        var target = Self.start
        target.size.width = 300
        var frame = FrameAnimation(
            from: Self.start,
            to: target,
            spring: Spring()
        )
        frame.hold()
        #expect(frame.frame.size == target.size)
    }

    @Test("Let go, it moves on at its speed and settles")
    func letGo() {
        var frame = FrameAnimation(
            from: Self.start,
            to: Self.start,
            spring: Spring()
        )
        frame.letGo(speed: CGVector(dx: 900, dy: 0), spring: Spring())
        #expect(frame.velocity[0] == 0)  // nothing was held
        frame.hold()
        let quick = Spring(response: 0.1)
        frame.letGo(speed: CGVector(dx: 900, dy: 0), spring: quick)
        #expect(frame.spring == quick)
        let atOnce = frame.step(dt: 1.0 / 60)
        #expect(!atOnce)
        #expect(frame.frame.minX > 0)
        var settled = false
        for _ in 0..<600 where !settled {
            settled = frame.step(dt: 1.0 / 60)
        }
        #expect(settled && frame.frame == Self.start)
    }

    @Test(
        "The engine writes the newest place once a refresh",
        .enabled(if: NSScreen.main != nil)
    )
    func engineHold() throws {
        let screen = try #require(NSScreen.screens.first)
        let display = try #require(screen.kiwiDisplayID)
        let engine = AnimationEngine()
        let id = WindowID(1)
        var writes: [(CGRect, FrameWrite)] = []
        var ended = 0
        engine.apply = { writes.append(($1, $2)) }
        engine.onAllAnimationsEnded = { ended += 1 }
        #expect(engine.hold([id: Self.start], on: screen))
        #expect(engine.activeCount == 1 && engine.isHeld(window: id))
        engine.tick(display: display, dt: 1.0 / 60)
        #expect(writes.isEmpty)
        engine.moveHeld([id: CGPoint(x: 5, y: 0)])
        engine.moveHeld([id: CGPoint(x: 9, y: 0)])
        engine.tick(display: display, dt: 1.0 / 60)
        engine.tick(display: display, dt: 1.0 / 60)
        #expect(writes.count == 1)
        #expect(writes.first?.0.minX == 9 && writes.first?.1 == .move)
        engine.letGo([:])
        #expect(engine.activeCount == 1 && ended == 0)
        engine.tick(display: display, dt: 1.0 / 60)
        #expect(engine.activeCount == 0 && ended == 1)
    }
}
