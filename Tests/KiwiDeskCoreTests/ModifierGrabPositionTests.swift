import AppKit
import ApplicationServices
import CoreGraphics
import Testing
import os

@testable import KiwiDeskCore

/// What a grab sends the app: a move sends the position alone once a
/// whole frame has gone first, until the window leaves its screen,
/// and the release sends the whole frame again. A resize sends every
/// frame whole. The element is the test process's own, so every block
/// rides the main queue and `drain` runs it.
@Suite("Modifier grab writes", .serialized)
@MainActor
struct ModifierGrabPositionTests {
    private static let window = WindowID(44)
    private static let frame = CGRect(x: 100, y: 100, width: 400, height: 300)
    private static let grab = CGPoint(x: 480, y: 390)
    private static let screens = [
        CGRect(x: 0, y: 0, width: 1000, height: 1000),
        CGRect(x: 1000, y: 0, width: 1000, height: 1000),
    ]

    private enum Write: Equatable, Sendable {
        case whole(CGRect)
        case position(CGPoint)
    }

    private final class Log: Sendable {
        private let store = OSAllocatedUnfairLock<[Write]>(initialState: [])
        func add(_ write: Write) { store.withLock { $0.append(write) } }
        func take() -> [Write] {
            store.withLock { all in
                defer { all = [] }
                return all
            }
        }
    }

    private func make(_ log: Log) -> KiwiCore {
        let core = makeTestCore()
        core.state.apply(
            .windowCreated(
                ManagedWindow(id: Self.window, pid: 900_044, appName: "App")
            )
        )
        // A float, so the release is its only later write.
        // Set in state: the verb would place it, in a glide.
        core.state.setFloating(Self.window, true)
        core.focusWindow(Self.window, warp: false)
        core.state.apply(.windowMoved(Self.window, Self.frame))
        core.frontStack = {
            [
                KiwiCore.FrontWindow(
                    number: CGWindowID(Self.window.raw),
                    pid: 900_044,
                    layer: 0,
                    frame: Self.frame
                )
            ]
        }
        core.tiler.allScreenBounds = { Self.screens }
        let element = AXUIElementCreateApplication(getpid())
        core.tiler.elementProvider = { _ in element }
        core.tiler.applier.writer = FrameWriter(
            setFrame: { frame, _ in log.add(.whole(frame)) },
            setPosition: { origin, _ in log.add(.position(origin)) },
            writeEUI: { _, _ in },
            setSize: { _, _ in }
        )
        core.tiler.applier.ownWindowMove = { _, _, _ in false }
        core.mouse.pointer.start()
        return core
    }

    /// One event, `dx` right of the grab point, written out.
    private func send(
        _ core: KiwiCore,
        _ phase: ModifierGrabEvent.Phase,
        _ action: ModifierDragAction = .move,
        dx: CGFloat = 0
    ) async {
        core.mouse.pointer.receive(
            PointerTapDelivery(
                grab: [
                    ModifierGrabEvent(
                        phase: phase,
                        action: action,
                        start: .drag,
                        chord: ModifierDragSettings.defaults.grabs
                            .first { $0.action == action }?.chord ?? [],
                        location: CGPoint(
                            x: Self.grab.x + dx,
                            y: Self.grab.y
                        ),
                        time: 0
                    )
                ],
                reenabled: false
            )
        )
        await withCheckedContinuation { done in
            DispatchQueue.main.async { done.resume() }
        }
    }

    private func moved(_ dx: CGFloat) -> CGRect {
        Self.frame.offsetBy(dx: dx, dy: 0)
    }

    @Test("a carried window gets positions between two whole frames")
    func positionsBetweenWholes() async {
        let log = Log()
        let core = make(log)
        await drainAll(log)
        await send(core, .began)
        await send(core, .moved, dx: 10)
        #expect(log.take() == [.whole(moved(10))])
        await send(core, .moved, dx: 20)
        await send(core, .moved, dx: 30)
        #expect(
            log.take()
                == [.position(moved(20).origin), .position(moved(30).origin)]
        )
        await send(core, .ended, dx: 30)
        #expect(log.take().first == .whole(moved(30)))
    }

    @Test("a change of screen sends whole frames from there on")
    func crossingSendsWholes() async {
        let log = Log()
        let core = make(log)
        await drainAll(log)
        await send(core, .began)
        await send(core, .moved, dx: 10)
        await send(core, .moved, dx: 20)
        #expect(log.take().last == .position(moved(20).origin))
        await send(core, .moved, dx: 900)
        await send(core, .moved, dx: 910)
        // Back on the first screen: still owed its size.
        await send(core, .moved, dx: 30)
        await send(core, .moved, dx: 40)
        #expect(
            log.take() == [900, 910, 30, 40].map { .whole(moved($0)) }
        )
        core.drag.cancel(Self.window)
    }

    @Test("a resize sends every frame whole")
    func resizeSendsWholes() async {
        let log = Log()
        let core = make(log)
        await drainAll(log)
        await send(core, .began, .resize)
        for dx: CGFloat in [10, 20, 30] {
            await send(core, .moved, .resize, dx: dx)
        }
        let writes = log.take()
        #expect(writes.count == 3)
        #expect(
            writes.allSatisfy {
                if case .whole = $0 { true } else { false }
            }
        )
        core.drag.cancel(Self.window)
    }

    /// Whatever the fixture itself wrote, out of the way.
    private func drainAll(_ log: Log) async {
        await withCheckedContinuation { done in
            DispatchQueue.main.async { done.resume() }
        }
        _ = log.take()
    }
}
