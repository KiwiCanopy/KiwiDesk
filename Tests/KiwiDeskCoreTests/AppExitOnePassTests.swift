import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// An app's quit lays out once, after its last window closed (#4433).
/// Each window used to pay a pass of its own, and one more came for
/// the app's own event. What the close-return hands the focus to is
/// read after that pass, since the rest of the quit can change it.
@Suite("A quit is one pass (#4433)", .serialized)
@MainActor
struct AppExitOnePassTests {
    private static let quitter: pid_t = 900_401
    private static let other: pid_t = 900_402
    private let one = SpaceID(1)
    private let two = SpaceID(2)

    @MainActor
    private final class Log {
        /// Each raise, with the passes that had run by then.
        var raised: [String] = []
        var passesAtRaise: [Int] = []
    }

    private func makeCore() -> (KiwiCore, WorkMeter, Log) {
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        core.tiler.animation.isEnabled = false
        core.state.workspaces.ensureSpace(one)
        core.state.workspaces.ensureSpace(two)
        core.state.workspaces.activate(one)
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        return (core, meter, record(core, meter))
    }

    private func record(_ core: KiwiCore, _ meter: WorkMeter) -> Log {
        let log = Log()
        let prefix = "close-return: raising "
        core.onLog = {
            guard $0.hasPrefix(prefix) else { return }
            log.raised.append(String($0.dropFirst(prefix.count)))
            log.passesAtRaise.append(
                meter.snapshot(reset: false).counts.retiles
            )
        }
        return log
    }

    private func add(
        _ id: UInt32,
        pid: pid_t,
        to space: SpaceID,
        in core: KiwiCore
    ) {
        core.state.windows.upsert(
            ManagedWindow(id: WindowID(id), pid: pid, appName: "App\(pid)")
        )
        core.state.workspaces.add(WindowID(id), to: space)
    }

    private func passes(_ meter: WorkMeter) -> Int {
        meter.snapshot(reset: false).counts.retiles
    }

    @Test("four windows and their app cost one pass, and still close singly")
    func quitIsOnePass() {
        let (core, meter, log) = makeCore()
        add(1, pid: Self.other, to: one, in: core)
        for id in UInt32(10)..<14 {
            add(id, pid: Self.quitter, to: one, in: core)
        }
        core.state.workspaces.focus(WindowID(13), in: one)
        var closed: [JSONValue?] = []
        core.bus.addSink { event, data in
            guard event == .windowDestroyed, case .object(let payload) = data
            else { return }
            #expect(payload["reason"] == .string("closed"))
            closed.append(payload["window_id"])
        }
        core.quitApp(Self.quitter)
        #expect(passes(meter) == 1)
        #expect(closed == (10..<14).map { .number(Double($0)) })
        #expect(log.raised == ["w1"])
        #expect(log.passesAtRaise == [1])
        #expect(core.resyncFold == nil)
    }

    /// The control: nothing waits for a quit that is not running.
    @Test("a window closing on its own still lays out at once")
    func singleCloseIsAtOnce() {
        let (core, meter, log) = makeCore()
        add(1, pid: Self.other, to: one, in: core)
        add(10, pid: Self.quitter, to: one, in: core)
        add(11, pid: Self.quitter, to: one, in: core)
        core.state.workspaces.focus(WindowID(11), in: one)
        core.handle(.windowDestroyed(WindowID(11), wasMinimized: false))
        #expect(passes(meter) == 1)
        #expect(log.raised.count == 1)
    }

    /// A subscriber acts at the second close: the first one's pick is
    /// stale by the time the raise runs.
    @Test("a focus moved during the quit is the one raised")
    func focusMovedDuringTheQuitStands() {
        let (core, _, log) = makeCore()
        add(1, pid: Self.other, to: one, in: core)
        add(2, pid: Self.other, to: one, in: core)
        add(10, pid: Self.quitter, to: one, in: core)
        add(11, pid: Self.quitter, to: two, in: core)
        core.state.workspaces.focus(WindowID(1), in: one)
        core.state.workspaces.focus(WindowID(10), in: one)
        var moved: WindowID?
        core.bus.addSink { [weak core] event, data in
            guard event == .windowDestroyed, let core,
                case .object(let payload) = data,
                payload["window_id"] == .number(11)
            else { return }
            let next = WindowID(core.focusedWindowID == WindowID(1) ? 2 : 1)
            core.state.apply(.windowFocused(next))
            moved = next
        }
        core.quitApp(Self.quitter)
        #expect(moved != nil)
        #expect(log.raised == moved.map { ["w\($0.raw)"] })
        #expect(core.focusedWindowID == moved)
    }

    /// The owed Space's own focus quits too, and that Space is not in
    /// front, so nothing else would hand its focus on.
    @Test(
        "a delayed close's return lands on a window that stays",
        arguments: [true, false]
    )
    func owedReturnSkipsTheDead(hasSurvivor: Bool) {
        let fx = DelayedCloseFixture()
        let (core, log) = fx.makeCore()
        add(UInt32(fx.fallback.raw), pid: fx.app, to: "1", in: core)
        if hasSurvivor { add(9, pid: fx.other, to: "1", in: core) }
        core.state.workspaces.focus(fx.fallback, in: "1")
        core.state.workspaces.focus(fx.closing, in: "1")
        fx.refuse(core)
        fx.keySuccessor(core)
        core.quitApp(fx.app)
        #expect(log.has("return owed in space 1"))
        #expect(!log.has("close-return: raising w\(fx.fallback.raw)"))
        #expect(log.has("close-return: raising w9") == hasSurvivor)
        #expect(
            core.state.workspaces.activeSpace == (hasSurvivor ? "1" : "2")
        )
    }

    /// The pass retires an emptied held Space (#1507), and only then
    /// is there a window to hand the focus to.
    @Test("a quit that empties the held Space in front hands the focus on")
    func emptiedHeldSpaceHandsOn() throws {
        let desk = HeldSpaceDesk()
        let core = try desk.docked()
        core.handle(.displaysChanged([desk.builtIn]))
        let held = SpaceID(6)
        #expect(core.state.workspaces[held]?.windows == [WindowID(12)])
        core.state.windows.upsert(
            ManagedWindow(id: WindowID(12), pid: Self.quitter, appName: "Q")
        )
        core.state.workspaces.activate(held)
        core.state.workspaces.focus(WindowID(12), in: held)
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        let log = record(core, meter)
        core.quitApp(Self.quitter)
        #expect(core.state.heldSpaces[held] == nil)
        #expect(core.state.workspaces[held] == nil)
        let focus = try #require(core.activeSpace?.focused)
        #expect(log.raised == ["w\(focus.raw)"])
    }

    @Test("a quit that empties a hidden temporary Space ends it")
    func emptiedTemporarySpaceEnds() throws {
        let desk = HeldSpaceDesk()
        let core = try desk.docked()
        core.execute(
            "move_to_space",
            args: [.string("9"), .number(12)]
        )
        #expect(core.isTemporary(SpaceID(9)))
        core.state.windows.upsert(
            ManagedWindow(id: WindowID(12), pid: Self.quitter, appName: "Q")
        )
        core.quitApp(Self.quitter)
        #expect(core.state.workspaces[SpaceID(9)] == nil)
    }
}
