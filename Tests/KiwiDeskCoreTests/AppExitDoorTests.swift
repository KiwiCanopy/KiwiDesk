import AppKit
import ApplicationServices
import Testing

@testable import KiwiDeskCore

/// An app's exit through the door production takes (#4002):
/// `EventLoop.appTerminated` closes each registered window ahead of
/// the app's own event, so what an exit decides about a live window
/// is decided at that close.
@Suite("An app's exit through its own door (#4002)", .serialized)
@MainActor
struct AppExitDoorTests {
    private final class ExitObserver: AppObserving {
        var onNotification: @MainActor (String, AXUIElement) -> Void = {
            _,
            _ in
        }
        var needsRegistrationRepair = false
        func observe(window: AXUIElement) {}
        func repairRegistration() {}
        func invalidate() {}
    }

    nonisolated static let quitter: pid_t = 900_101
    nonisolated static let other: pid_t = 900_102
    private let one = SpaceID(1)

    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-exit-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        core.state.workspaces.ensureSpace(one)
        core.state.workspaces.activate(one)
        return core
    }

    /// A window as the loop tracks one: registered and folded.
    private func open(_ id: UInt32, pid: pid_t, in core: KiwiCore) {
        core.eventLoop.elements[pid, default: [:]][WindowID(id)] =
            AXUIElementCreateApplication(pid)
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
    }

    /// The compositor still hosts the windows on a Desktop nobody
    /// shows, as it can for a quit met by a Desktop switch.
    private func hostOnHiddenDesktop(_ core: KiwiCore) {
        core.desktopMemory.topology.pinnedSpaces = [
            authoritySpace(1, display: "UUID-A", current: true),
            authoritySpace(4, display: "UUID-A"),
        ]
        core.desktopMemory.readWindowSpace = { _ in .hosted(4) }
    }

    private func destroyed(
        _ events: [(KiwiNotification, JSONValue)]
    ) -> [[String: JSONValue]] {
        events.compactMap { event, data in
            guard event == .windowDestroyed,
                case .object(let payload) = data
            else { return nil }
            return payload
        }
    }

    @Test("every window of a quit app closes, wherever it was hosted")
    func exitIsAClose() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        open(1, pid: Self.quitter, in: core)
        open(2, pid: Self.quitter, in: core)
        hostOnHiddenDesktop(core)
        var events: [(KiwiNotification, JSONValue)] = []
        core.bus.addSink { events.append(($0, $1)) }
        core.eventLoop.appTerminated(pid: Self.quitter)
        #expect(core.crash.rollback.departures.map(\.closed) == [true, true])
        #expect(core.state.awayWindows.isEmpty)
        let gone = destroyed(events)
        #expect(gone.count == 2)
        for event in gone {
            #expect(event["reason"] == .string("closed"))
            #expect(event["app"] == .string("App\(Self.quitter)"))
            #expect(event["space_id"] == .string("1"))
        }
    }

    /// The control, and the marker is compared with the window's app:
    /// another app's window leaving inside the span only left.
    @Test(
        "the same removal of a running app's window is vanished",
        arguments: [nil, quitter]
    )
    func runningAppVanishes(exiting: pid_t?) {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        open(1, pid: Self.other, in: core)
        hostOnHiddenDesktop(core)
        core.eventLoop.exitInFlight = exiting
        core.handle(.windowDestroyed(WindowID(1), wasMinimized: false))
        #expect(core.crash.rollback.departures.map(\.closed) == [false])
        #expect(core.state.awayWindows[WindowID(1)] != nil)
    }

    @Test("a quit forgets its windows' BSP splits")
    func exitForgetsSplits() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        open(1, pid: Self.quitter, in: core)
        open(2, pid: Self.other, in: core)
        let split = {
            core.sessionRatios(of: self.one).bspSplits?
                .ratio(of: WindowID(1), sideBySide: true)
        }
        core.state.apply(.windowFocused(WindowID(1)))
        core.execute("resize", args: [.string("x"), .number(200)])
        #expect(split() != nil)
        hostOnHiddenDesktop(core)
        core.eventLoop.appTerminated(pid: Self.quitter)
        #expect(split() == nil)
    }

    /// A reconcile that meets the exit drops the observer, so a
    /// terminate announced without a pid finds nothing after it.
    @Test("a reconcile that finds the app gone ends what it left")
    func reconcileMeetsTheExit() {
        let core = makeCore()
        open(1, pid: Self.quitter, in: core)
        core.eventLoop.elements[Self.quitter] = nil
        core.handle(.windowHidden(WindowID(1)))
        let loop = core.eventLoop
        loop.observers[Self.quitter] = ExitObserver()
        loop.processIdentity.runs = { _ in false }
        loop.reconcile(
            pid: Self.quitter,
            app: AppRef(bundleID: "com.test.quit", name: "Quit"),
            prefetched: PrefetchedWindows(
                elements: [],
                trackedAtRead: [],
                policy: nil
            )
        )
        #expect(loop.observers[Self.quitter] == nil)
        #expect(core.state.departedOwners.isEmpty)
        #expect(core.state.rememberedSpaces[WindowID(1)] == nil)
    }

    /// The queued-notification route reads the same exit.
    @Test("a notification that finds the app gone closes its windows")
    func notificationMeetsTheExit() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        open(1, pid: Self.quitter, in: core)
        hostOnHiddenDesktop(core)
        let loop = core.eventLoop
        loop.observers[Self.quitter] = ExitObserver()
        loop.activationPolicy = { _ in nil }
        loop.processIdentity.runs = { _ in false }
        loop.handle(
            kAXWindowCreatedNotification,
            AXUIElementCreateApplication(Self.quitter),
            pid: Self.quitter,
            app: AppRef(bundleID: "com.test.quit", name: "Quit")
        )
        #expect(loop.observers[Self.quitter] == nil)
        #expect(core.crash.rollback.departures.map(\.closed) == [true])
        #expect(core.state.awayWindows.isEmpty)
    }

    /// An exiting app can still be listed, its policy `.prohibited`.
    @Test("a sync that finds the app gone closes its windows")
    func syncMeetsTheExit() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        open(1, pid: Self.quitter, in: core)
        hostOnHiddenDesktop(core)
        let loop = core.eventLoop
        loop.observers[Self.quitter] = ExitObserver()
        loop.processIdentity.runs = { _ in false }
        loop.syncObservation(
            for: RunningApp(
                pid: Self.quitter,
                activationPolicy: .prohibited,
                ref: AppRef(bundleID: "com.test.quit", name: "Quit")
            ),
            scanWindowsAtAttach: false
        )
        #expect(loop.observers[Self.quitter] == nil)
        #expect(core.crash.rollback.departures.map(\.closed) == [true])
        #expect(core.state.awayWindows.isEmpty)
    }

    @Test("the marker ends with the closes, and a let-go sets none")
    func markerEnds() {
        let core = makeCore()
        open(1, pid: Self.quitter, in: core)
        open(2, pid: Self.other, in: core)
        var seen: [pid_t?] = []
        core.bus.addSink { event, _ in
            if event == .windowDestroyed {
                seen.append(core.eventLoop.exitInFlight)
            }
        }
        core.eventLoop.appTerminated(pid: Self.quitter)
        #expect(core.eventLoop.exitInFlight == nil)
        core.eventLoop.detach(pid: Self.other, as: .unmanaged)
        #expect(seen == [Self.quitter, nil])
    }

    /// A handler of a close can let another app go inside the span: a
    /// float rule it writes reconciles every app.
    @Test("a detach inside the closes leaves the marker standing")
    func nestedDetachKeepsTheMarker() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        open(1, pid: Self.quitter, in: core)
        open(2, pid: Self.quitter, in: core)
        open(3, pid: Self.other, in: core)
        hostOnHiddenDesktop(core)
        var reasons: [WindowID: JSONValue] = [:]
        core.bus.addSink { [weak core] event, data in
            guard event == .windowDestroyed, let core,
                case .object(let payload) = data,
                case .number(let id)? = payload["window_id"]
            else { return }
            reasons[WindowID(UInt32(id))] = payload["reason"]
            if id == 1 {
                core.eventLoop.detach(pid: Self.other, as: .unmanaged)
            }
        }
        core.eventLoop.appTerminated(pid: Self.quitter)
        #expect(
            reasons == [
                WindowID(1): .string("closed"),
                WindowID(3): .string("vanished"),
                WindowID(2): .string("closed"),
            ]
        )
    }

    /// Closed rather than away, the window is on no ledger whose end
    /// would end these.
    @Test("a quit forgets its window's Desktop focus")
    func exitRetiresTheDesktopFocus() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        open(1, pid: Self.quitter, in: core)
        hostOnHiddenDesktop(core)
        core.desktopMemory.honoredFocus = [one: [4: WindowID(1)]]
        core.desktopMemory.lastHonoredOn = [4: WindowID(1)]
        core.eventLoop.appTerminated(pid: Self.quitter)
        #expect(core.desktopMemory.lastHonoredOn.isEmpty)
        let honored = core.desktopMemory.honoredFocus.values.flatMap(\.values)
        #expect(honored.isEmpty)
    }

    /// A maximized window is picked ahead of the Space's own focus, so
    /// its close reports no focus loss to hand on.
    @Test("a quitting maximized window leaves the raise to the survivor")
    func exitSkipsAQuittingMaximized() {
        let core = makeCore()
        open(3, pid: Self.other, in: core)
        open(10, pid: Self.quitter, in: core)
        open(11, pid: Self.quitter, in: core)
        core.state.setFloating(WindowID(3), true)
        core.state.setFloating(WindowID(10), true)
        core.state.apply(.windowFocused(WindowID(11)))
        #expect(core.execute("toggle_maximized").isSuccess)
        core.state.apply(.windowFocused(WindowID(3)))
        core.state.apply(.windowFocused(WindowID(10)))
        let space = core.activeSpace
        #expect(
            space.flatMap(core.state.maximizedWindow(of:)) == WindowID(11)
        )
        var log: [String] = []
        core.onLog = { log.append($0) }
        core.eventLoop.appTerminated(pid: Self.quitter)
        let raised = log.filter { $0.hasPrefix("close-return: raising") }
        #expect(raised == ["close-return: raising w3"])
    }

    /// The focus goes past a sibling that is quitting too.
    @Test("a quit raises no window of the app that quit")
    func exitRaisesNoSibling() {
        let core = makeCore()
        open(3, pid: Self.other, in: core)
        for id in UInt32(10)..<16 { open(id, pid: Self.quitter, in: core) }
        core.state.apply(.windowFocused(WindowID(10)))
        var log: [String] = []
        core.onLog = { log.append($0) }
        core.eventLoop.appTerminated(pid: Self.quitter)
        let raised = log.filter { $0.hasPrefix("close-return: raising") }
        #expect(raised == ["close-return: raising w3"])
        #expect(core.focusedWindowID == WindowID(3))
    }
}
