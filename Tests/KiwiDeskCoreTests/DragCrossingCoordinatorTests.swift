import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

@Suite("DragCrossingCoordinator", .serialized)
@MainActor
struct DragCrossingCoordinatorTests {
    private let home = PlacementID(display: DisplayID(1), area: 0)
    /// Another area of the home screen, so the suite tells an area
    /// seam from a screen seam (#3574).
    private let foreign = PlacementID(display: DisplayID(1), area: 1)

    /// Left half of the plane is area 0, right half area 1.
    private func makeCoordinator() -> DragCrossingCoordinator {
        let crossing = DragCrossingCoordinator()
        crossing.dwell = 0.05
        crossing.placementAt = { [home, foreign] point in
            point.x < 1000 ? home : foreign
        }
        return crossing
    }

    @Test("A dwell on a foreign area fires one crossing")
    func dwellFires() async throws {
        let crossing = makeCoordinator()
        var fired: [PlacementID] = []
        crossing.onCross = { _, target in
            fired.append(target)
        }
        let id = WindowID(1)
        let onForeign = CGPoint(x: 1500, y: 100)
        crossing.moved(
            id,
            cursor: onForeign,
            home: home
        )
        let dwell = crossing.dwellTask
        #expect(dwell != nil, "the move armed no dwell")
        // Same-area moves must keep the armed dwell running,
        // not restart it — which is the identity of the handle,
        // asserted rather than hoped for the way re-arming
        // inside a poll loop had to (#994).
        crossing.moved(
            id,
            cursor: onForeign,
            home: home
        )
        #expect(crossing.dwellTask == dwell)
        // Await the dwell's own timeline rather than poll a wall
        // clock for `fired` (`tests.md` ▸ Async tests): the fire
        // lands on the main actor, so a deadline measured the
        // other suites' occupancy of it and not this dwell.
        await dwell?.value
        // Grace window so a wrong second fire would show up.
        try await Task.sleep(nanoseconds: 100_000_000)
        #expect(fired == [foreign])
    }

    @Test("Returning home before the dwell disarms it")
    func returnHomeDisarms() async throws {
        let crossing = makeCoordinator()
        var fired = 0
        crossing.onCross = { _, _ in fired += 1 }
        let id = WindowID(1)
        crossing.moved(
            id,
            cursor: CGPoint(x: 1500, y: 100),
            home: home
        )
        // Back in the home area before the dwell elapses:
        // the seam-skim case the debounce exists for.
        crossing.moved(
            id,
            cursor: CGPoint(x: 100, y: 100),
            home: home
        )
        try await Task.sleep(nanoseconds: 150_000_000)
        #expect(fired == 0)
    }

    @Test("A cursor over no placement disarms the dwell")
    func nowhereDisarms() async throws {
        let crossing = makeCoordinator()
        var fired = 0
        crossing.onCross = { _, _ in fired += 1 }
        let id = WindowID(1)
        // Arm toward a placement that then stops resolving
        // (topology change mid-drag).
        crossing.placementAt = { [foreign] _ in foreign }
        crossing.moved(
            id,
            cursor: CGPoint(x: 1500, y: 100),
            home: home
        )
        crossing.placementAt = { _ in nil }
        crossing.moved(
            id,
            cursor: CGPoint(x: 1500, y: 100),
            home: home
        )
        try await Task.sleep(nanoseconds: 150_000_000)
        #expect(fired == 0)
    }

    @Test("endGesture disarms the pending dwell and reports")
    func endGestureDisarms() async throws {
        let crossing = makeCoordinator()
        var fired = 0
        crossing.onCross = { _, _ in fired += 1 }
        let id = WindowID(1)
        crossing.moved(
            id,
            cursor: CGPoint(x: 1500, y: 100),
            home: home
        )
        // Nothing crossed yet — the drop landed before the
        // dwell elapsed (the fast flick #492 still owns).
        #expect(crossing.endGesture(id) == false)
        try await Task.sleep(nanoseconds: 150_000_000)
        #expect(fired == 0)
    }

    @Test("Gesture bookkeeping: origin once, crossed, cleared")
    func gestureBookkeeping() {
        let crossing = makeCoordinator()
        let id = WindowID(1)
        crossing.recordOriginIfNeeded(id, space: "A", index: 2)
        // A second crossing keeps the FIRST home — that is the
        // abnormal-cancel restore point.
        crossing.recordOriginIfNeeded(id, space: "B", index: 0)
        #expect(crossing.origin(for: id)?.space == SpaceID("A"))
        #expect(crossing.origin(for: id)?.index == 2)
        #expect(crossing.hasCrossed(id) == false)
        crossing.markCrossed(id)
        #expect(crossing.hasCrossed(id))
        #expect(crossing.endGesture(id) == true)
        // Ended: a reused WindowID starts clean.
        #expect(crossing.origin(for: id) == nil)
        #expect(crossing.hasCrossed(id) == false)
    }

    @Test("rekey moves the gesture record; the dwell dies")
    func rekeyTransfersGesture() async throws {
        let crossing = makeCoordinator()
        var fired = 0
        crossing.onCross = { _, _ in fired += 1 }
        let old = WindowID(1)
        let new = WindowID(9)
        crossing.recordOriginIfNeeded(old, space: "A", index: 1)
        crossing.markCrossed(old)
        crossing.moved(
            old,
            cursor: CGPoint(x: 1500, y: 100),
            home: home
        )
        crossing.rekey(old: old, new: new)
        // The bookkeeping follows the id swap (#308)…
        #expect(crossing.origin(for: new)?.space == SpaceID("A"))
        #expect(crossing.origin(for: new)?.index == 1)
        #expect(crossing.hasCrossed(new))
        #expect(crossing.origin(for: old) == nil)
        // …but the armed dwell dies with the aborted gesture.
        try await Task.sleep(nanoseconds: 150_000_000)
        #expect(fired == 0)
    }

    @Test("The key left is the first crossing's, followed and cleared")
    func keyLeftLifetime() {
        let crossing = makeCoordinator()
        let id = WindowID(1)
        let key = WindowID(2)
        crossing.recordOriginIfNeeded(id, space: "A", index: 0, keyLeft: key)
        crossing.recordOriginIfNeeded(id, space: "B", index: 0, keyLeft: id)
        #expect(crossing.keyLeft(id) == key)
        // The key window's own tab switch (#308).
        crossing.rekey(old: key, new: WindowID(8))
        #expect(crossing.keyLeft(id) == WindowID(8))
        crossing.rekey(old: id, new: WindowID(9))
        #expect(crossing.keyLeft(WindowID(9)) == WindowID(8))
        crossing.endGesture(WindowID(9))
        #expect(crossing.keyLeft(WindowID(9)) == nil)
    }

    @Test("A sticky refusal is remembered for the gesture")
    func stickyRefusalOnce() {
        let crossing = makeCoordinator()
        let id = WindowID(1)
        #expect(crossing.stickyRefused(id) == false)
        crossing.markStickyRefused(id)
        #expect(crossing.stickyRefused(id))
        crossing.endGesture(id)
        #expect(crossing.stickyRefused(id) == false)
    }
}
