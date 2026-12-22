import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A departed window whose app quits cannot come back, so its
/// `hidden`, `vanished` or `minimized` is followed by one `closed`
/// (#4046), through the real event handler.
@Suite("An app's exit closes its departed windows (#4046)", .serialized)
@MainActor
struct DepartedAtExitTests {
    private let one = SpaceID(1)
    private let seven = SpaceID(7)
    private let quitter: pid_t = 900_201
    private let other: pid_t = 900_202

    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-departed-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        core.state.workspaces.ensureSpace(one)
        core.state.workspaces.ensureSpace(seven)
        core.state.workspaces.activate(one)
        return core
    }

    private func open(
        _ id: UInt32,
        pid: pid_t,
        in space: SpaceID,
        of core: KiwiCore
    ) {
        core.handle(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(id),
                    pid: pid,
                    appName: "App\(pid)",
                    appBundleID: "com.test.app\(pid)"
                )
            )
        )
        core.state.workspaces.add(WindowID(id), to: space)
    }

    private final class Log {
        var gone: [[String: JSONValue]] = []
    }

    /// Every `window_destroyed` from here on.
    private func listen(_ core: KiwiCore) -> Log {
        let log = Log()
        core.bus.addSink { event, data in
            guard event == .windowDestroyed,
                case .object(let payload) = data
            else { return }
            log.gone.append(payload)
        }
        return log
    }

    private func expectClosed(
        _ event: [String: JSONValue]?,
        _ id: UInt32,
        space: JSONValue,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(
            event == [
                "window_id": .number(Double(id)),
                "app": .string("App\(quitter)"),
                "bundle_id": .string("com.test.app\(quitter)"),
                "space_id": space,
                "reason": .string("closed"),
                "desktop": .null,
            ],
            sourceLocation: sourceLocation
        )
    }

    @Test("a hidden window is closed at its app's quit")
    func hiddenWindowCloses() {
        let core = makeCore()
        open(20, pid: quitter, in: seven, of: core)
        core.handle(.windowHidden(WindowID(20)))
        let log = listen(core)
        core.quitApp(quitter)
        #expect(log.gone.count == 1)
        expectClosed(log.gone.first, 20, space: .string("7"))
    }

    @Test("a window on an unshown Desktop is closed at its app's quit")
    func awayWindowCloses() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        open(20, pid: quitter, in: seven, of: core)
        core.desktopMemory.topology.pinnedSpaces = [
            authoritySpace(1, display: "UUID-A", current: true),
            authoritySpace(4, display: "UUID-A"),
        ]
        core.desktopMemory.readWindowSpace = { _ in .hosted(4) }
        core.handle(.windowDestroyed(WindowID(20), wasMinimized: false))
        #expect(core.state.awayWindows[WindowID(20)] != nil)
        let log = listen(core)
        core.quitApp(quitter)
        #expect(log.gone.count == 1)
        expectClosed(log.gone.first, 20, space: .string("7"))
    }

    @Test("a minimized window is closed, in no Space, at its app's quit")
    func minimizedWindowCloses() {
        let core = makeCore()
        open(20, pid: quitter, in: seven, of: core)
        core.handle(.windowDestroyed(WindowID(20), wasMinimized: true))
        let log = listen(core)
        core.quitApp(quitter)
        #expect(log.gone.count == 1)
        expectClosed(log.gone.first, 20, space: .null)
    }

    /// A pocketed window is in no Space, so no departed filing names
    /// it, save a stale one an earlier hide left.
    @Test(
        "a hidden pocketed window is closed at its app's quit",
        arguments: [false, true]
    )
    func pocketedWindowCloses(hiddenBefore: Bool) {
        let core = makeCore()
        open(20, pid: quitter, in: one, of: core)
        if hiddenBefore {
            core.handle(.windowHidden(WindowID(20)))
            open(20, pid: quitter, in: one, of: core)
        }
        #expect(
            (core.state.rememberedSpaces[WindowID(20)] != nil)
                == hiddenBefore
        )
        core.state.markPocketWindow(WindowID(20))
        core.state.pocketWindow(WindowID(20))
        #expect(core.state.isPocketed(WindowID(20)))
        core.handle(.windowHidden(WindowID(20)))
        let log = listen(core)
        core.quitApp(quitter)
        #expect(log.gone.count == 1)
        expectClosed(log.gone.first, 20, space: .null)
        #expect(core.state.pocket.isEmpty)
    }

    /// The away ledger skips a transient overlay, which `vanished`
    /// all the same.
    @Test("an overlay left on another Desktop is closed at the quit")
    func vanishedOverlayCloses() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        open(20, pid: quitter, in: one, of: core)
        core.state.windows.setTransientOverlay(WindowID(20), true)
        core.desktopMemory.topology.pinnedSpaces = [
            authoritySpace(1, display: "UUID-A", current: true),
            authoritySpace(4, display: "UUID-A"),
        ]
        core.desktopMemory.readWindowSpace = { _ in .hosted(4) }
        let log = listen(core)
        core.handle(.windowDestroyed(WindowID(20), wasMinimized: false))
        #expect(log.gone.first?["reason"] == .string("vanished"))
        #expect(core.state.awayWindows.isEmpty)
        core.quitApp(quitter)
        #expect(log.gone.count == 2)
        expectClosed(log.gone.last, 20, space: .string("1"))
    }

    /// A native-tab re-key onto a minimized id leaves its minimize
    /// record beside a live window.
    @Test("a live window with a stale minimize record is closed once")
    func staleMinimizeClosesOnce() {
        let core = makeCore()
        open(20, pid: quitter, in: one, of: core)
        open(21, pid: quitter, in: one, of: core)
        core.handle(.windowDestroyed(WindowID(21), wasMinimized: true))
        core.state.apply(.windowRekeyed(WindowID(20), WindowID(21)))
        #expect(core.state.windows[WindowID(21)] != nil)
        #expect(core.state.minimizeOrder.map(\.id) == [WindowID(21)])
        let log = listen(core)
        core.quitApp(quitter)
        #expect(log.gone.count == 1)
    }

    /// A live window and three departed ones, each closed once; a
    /// second exit, and another app's, close nothing.
    @Test("each window of the quit app is closed once")
    func eachClosesOnce() {
        let core = makeCore()
        for id in UInt32(20)...23 { open(id, pid: quitter, in: one, of: core) }
        open(30, pid: other, in: one, of: core)
        core.handle(.windowHidden(WindowID(21)))
        core.handle(.windowHidden(WindowID(22)))
        core.handle(.windowDestroyed(WindowID(23), wasMinimized: true))
        core.handle(.windowHidden(WindowID(30)))
        let log = listen(core)
        core.quitApp(quitter)
        core.quitApp(quitter)
        let ids = log.gone.compactMap { $0["window_id"] }
        #expect(ids == [.number(20), .number(21), .number(22), .number(23)])
        #expect(log.gone.allSatisfy { $0["reason"] == .string("closed") })
    }

    /// The handler runs on the state the exit left.
    @Test("a listener finds the window already gone")
    func listenerReadsTheEndedState() {
        let core = makeCore()
        open(20, pid: quitter, in: seven, of: core)
        core.handle(.windowHidden(WindowID(20)))
        var held: [Bool] = []
        core.bus.addSink { [weak core] event, _ in
            guard event == .windowDestroyed, let core else { return }
            held.append(core.spaceHoldsNothing(self.seven))
        }
        core.quitApp(quitter)
        #expect(held == [true])
    }

    @Test("an unhidden window is owed no close of its own")
    func returnedWindowClosesOnce() {
        let core = makeCore()
        open(20, pid: quitter, in: one, of: core)
        core.handle(.windowHidden(WindowID(20)))
        open(20, pid: quitter, in: one, of: core)
        let log = listen(core)
        core.quitApp(quitter)
        #expect(log.gone.count == 1)
    }
}
