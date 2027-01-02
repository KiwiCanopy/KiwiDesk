import AppKit
import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// A move grab drops in its release's own turn: the tap saw the
/// release, so nothing waits out the drag's quiet time. The drop is
/// judged by what the grab commanded and where it was released, and
/// a slow app's late answers change nothing after it.
@Suite(
    "Modifier grab drop at the release",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct ModifierGrabDropTests {
    private static let first = WindowID(1)
    private static let second = WindowID(2)

    private final class Log {
        var ends: [(start: CGRect, end: CGRect)] = []
    }

    /// Two tiles in their slots, the first under the pointer.
    private struct Desk {
        let core: KiwiCore
        let home: CGRect
        let other: CGRect
        var grab: CGPoint { CGPoint(x: home.midX, y: home.midY) }
        var over: CGPoint { CGPoint(x: other.midX, y: other.midY) }

        @MainActor
        func send(
            _ phase: ModifierGrabEvent.Phase,
            _ action: ModifierDragAction = .move,
            start: ModifierDragStart = .drag,
            at point: CGPoint?
        ) {
            core.mouse.pointer.receive(
                PointerTapDelivery(
                    grab: [
                        ModifierGrabEvent(
                            phase: phase,
                            action: action,
                            start: start,
                            chord: ModifierDragSettings.defaults.grabs
                                .first { $0.action == action }?.chord ?? [],
                            location: point,
                            time: 0
                        )
                    ],
                    reenabled: false
                )
            )
        }

        @MainActor var order: [WindowID]? { core.activeSpace?.windows }
    }

    private func makeDesk() throws -> Desk {
        let core = makeTestCore()
        for id in [Self.first, Self.second] {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(id: id, pid: 900_061, appName: "App")
                )
            )
        }
        let slots = core.shownSlots()
        let home = try #require(slots[Self.first])
        let other = try #require(slots[Self.second])
        core.state.apply(.windowMoved(Self.first, home))
        core.state.apply(.windowMoved(Self.second, other))
        core.frontStack = {
            [
                KiwiCore.FrontWindow(
                    number: CGWindowID(Self.first.raw),
                    pid: 900_061,
                    layer: 0,
                    frame: home
                )
            ]
        }
        // The live pointer has moved on, to no slot at all.
        core.drag.cursorLocation = {
            GeometryUtils.axPoint(CGPoint(x: -9000, y: -9000))
        }
        core.mouse.pointer.start()
        return Desk(core: core, home: home, other: other)
    }

    private func record(_ core: KiwiCore) -> Log {
        let log = Log()
        let drop = core.drag.onDragEnd
        core.drag.onDragEnd = { id, start, end in
            log.ends.append((start, end))
            drop(id, start, end)
        }
        return log
    }

    @Test("the release swaps at once, where it was released")
    func dropsInTheReleasesTurn() throws {
        let desk = try makeDesk()
        let log = record(desk.core)
        desk.send(.began, at: desk.grab)
        desk.send(.moved, at: desk.over)
        #expect(desk.order == [Self.first, Self.second])
        desk.send(.ended, at: desk.over)
        #expect(log.ends.count == 1)
        #expect(log.ends.first?.start == desk.home)
        #expect(desk.order == [Self.second, Self.first])
        #expect(!desk.core.drag.hasGesture(Self.first))
        #expect(desk.core.drag.settleTask(for: Self.first) == nil)
    }

    @Test("a hover grab drops with no button to read")
    func hoverDrops() throws {
        let desk = try makeDesk()
        // The physical button may still read down.
        desk.core.drag.isMousePressed = { true }
        desk.send(.began, start: .hover, at: desk.grab)
        desk.send(.moved, start: .hover, at: desk.over)
        desk.send(.ended, start: .hover, at: desk.over)
        #expect(desk.order == [Self.second, Self.first])
    }

    /// A stop or a config load ends a grab nobody let go of: a drop
    /// in its turn would move windows inside that teardown.
    @Test("a grab ended from outside keeps the settle")
    func endWithNoPoint() throws {
        let desk = try makeDesk()
        let core = desk.core
        let log = record(core)
        desk.send(.began, at: desk.grab)
        desk.send(.moved, at: desk.over)
        desk.send(.ended, at: nil)
        #expect(log.ends.isEmpty)
        #expect(desk.order == [Self.first, Self.second])
        #expect(core.drag.settleTask(for: Self.first) != nil)
        #expect(core.modifierGrabOwns(Self.first))
        core.drag.cancel(Self.first)
    }

    @Test("the drop takes the commanded frame, never the app's lag")
    func commandedFrameWins() throws {
        let desk = try makeDesk()
        let core = desk.core
        var reads = 0
        core.drag.liveFrame = { _ in
            reads += 1
            return CGRect(x: 1, y: 2, width: 30, height: 40)
        }
        var atDrop: CGRect?
        core.drag.onDragEnd = { id, _, end in
            atDrop = core.state.windows[id]?.frame
            #expect(core.drag.dropFrame(id, reported: end) == end)
        }
        desk.send(.began, at: desk.grab)
        desk.send(.moved, at: desk.over)
        // A lagging answer to an earlier write, folded meanwhile.
        core.handle(.windowMoved(Self.first, desk.home))
        desk.send(.ended, at: desk.over)
        #expect(
            atDrop
                == desk.home.offsetBy(
                    dx: desk.over.x - desk.grab.x,
                    dy: desk.over.y - desk.grab.y
                )
        )
        #expect(reads == 0)
        // The control: a hand drag's drop asks the app.
        _ = core.drag.dropFrame(Self.first, reported: desk.home)
        #expect(reads == 1)
    }

    @Test("a slow app's late answer leaves the window in its slot")
    func lateAnswerMovesNothing() throws {
        let desk = try makeDesk()
        let core = desk.core
        desk.send(.began, at: desk.grab)
        desk.send(.moved, at: desk.over)
        desk.send(.ended, at: desk.over)
        let slot = try #require(core.shownSlots()[Self.first])
        #expect(core.tiler.commandedFrame(of: Self.first) == slot)
        let log = record(core)
        let stale = desk.home.offsetBy(dx: 37, dy: 11)
        core.handle(.windowMoved(Self.first, stale))
        #expect(!core.drag.hasGesture(Self.first))
        #expect(log.ends.isEmpty)
        #expect(desk.order == [Self.second, Self.first])
        #expect(core.shownSlots()[Self.first] == slot)
        // State took the stale frame, so the next pass sends the
        // window to its slot again rather than reading it as there.
        core.retile(pass: .reissue)
        #expect(core.tiler.commandedFrame(of: Self.first) == slot)
    }

    @Test("a press that moved nothing drops nothing")
    func clickDropsNothing() throws {
        let desk = try makeDesk()
        let log = record(desk.core)
        desk.send(.began, at: desk.grab)
        desk.send(.ended, at: desk.grab)
        #expect(log.ends.isEmpty)
    }

    @Test("a click that moved nothing leaves an earlier drop waiting")
    func clickLeavesAnEarlierGesture() throws {
        let desk = try makeDesk()
        let core = desk.core
        let log = record(core)
        desk.send(.began, .resize, at: desk.grab)
        desk.send(.moved, .resize, at: desk.over)
        desk.send(.ended, .resize, at: desk.over)
        desk.send(.began, at: desk.grab)
        desk.send(.ended, at: desk.grab)
        #expect(log.ends.isEmpty)
        #expect(core.drag.settleTask(for: Self.first) != nil)
        core.drag.cancel(Self.first)
    }

    @Test("a move that left its screen keeps the settle")
    func crossingWaits() throws {
        let desk = try makeDesk()
        let core = desk.core
        let log = record(core)
        let away = desk.home.offsetBy(dx: 20_000, dy: 0)
        core.tiler.allScreenBounds = {
            [desk.home.union(desk.other), away.insetBy(dx: -50, dy: -50)]
        }
        desk.send(.began, at: desk.grab)
        desk.send(.moved, at: CGPoint(x: away.midX, y: away.midY))
        desk.send(.moved, at: desk.over)
        desk.send(.ended, at: desk.over)
        #expect(log.ends.isEmpty)
        #expect(core.drag.settleTask(for: Self.first) != nil)
        core.drag.cancel(Self.first)
    }

    @Test("a resize grab and a title-bar drag keep the settle")
    func othersWait() throws {
        let desk = try makeDesk()
        let core = desk.core
        let log = record(core)
        desk.send(.began, .resize, at: desk.grab)
        desk.send(.moved, .resize, at: desk.over)
        desk.send(.ended, .resize, at: desk.over)
        #expect(log.ends.isEmpty)
        #expect(core.drag.settleTask(for: Self.first) != nil)
        core.drag.cancel(Self.first)
        core.modifierGrab.released = nil
        core.drag.windowMoved(
            Self.first,
            frame: desk.home.offsetBy(dx: 40, dy: 0),
            validated: true,
            answersPress: true,
            previous: desk.home
        )
        #expect(log.ends.isEmpty)
        #expect(core.drag.settleTask(for: Self.first) != nil)
        core.drag.cancel(Self.first)
    }
}
