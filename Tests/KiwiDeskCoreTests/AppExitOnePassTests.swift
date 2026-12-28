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

    /// Row [10, 11, 12, 1, 2]: 12 closes at slot 2 and hands the focus
    /// to its neighbour, whose slot is 0 once the other two are gone.
    @Test("the slot counts only the windows still ahead of it")
    func slotCountsWhatIsLeft() throws {
        let (core, _, _) = makeCore()
        core.setSpaceMode(one, .scrolling, keepingSizes: false)
        for id in UInt32(10)..<13 {
            add(id, pid: Self.quitter, to: one, in: core)
        }
        add(1, pid: Self.other, to: one, in: core)
        add(2, pid: Self.other, to: one, in: core)
        core.state.workspaces.focus(WindowID(12), in: one)
        var first: CloseReturnDebt?
        core.foldingResync(.reconcile) {
            for id: UInt32 in [12, 10, 11] {
                core.handle(
                    .windowDestroyed(WindowID(id), wasMinimized: false)
                )
                first = first ?? core.resyncFold?.closeReturns.plain
            }
        }
        let debt = try #require(first)
        #expect(debt.slot(in: [10, 11, 1, 2].map(WindowID.init)) == 2)
        let row = core.state.workspaces[one]?.windows ?? []
        #expect(row == [1, 2].map(WindowID.init))
        #expect(debt.slot(in: row) == 0)
    }

    /// One read that lists neither window: no quit, so nothing else
    /// tells the first close that its pick goes too.
    @Test("two closes in one read hand the focus on once")
    func oneReturnPerFold() {
        let (core, _, log) = makeCore()
        for id: UInt32 in [10, 11, 1] {
            add(id, pid: Self.other, to: one, in: core)
        }
        core.state.workspaces.focus(WindowID(10), in: one)
        core.foldingResync(.reconcile) {
            for _ in 0..<2 {
                guard let id = core.focusedWindowID else { return }
                core.handle(.windowDestroyed(id, wasMinimized: false))
            }
        }
        #expect(log.raised.count == 1)
        #expect(log.raised.first == core.focusedWindowID.map { "w\($0.raw)" })
    }

    /// The close dates the record, so a press during the rest of the
    /// quit still reads as made since (#3932).
    @Test("an emptied Space is dated at its close, not after the pass")
    func emptiedIsDated() throws {
        let (core, _, _) = makeCore()
        add(10, pid: Self.quitter, to: one, in: core)
        add(11, pid: Self.quitter, to: two, in: core)
        core.state.workspaces.focus(WindowID(10), in: one)
        let closed = Date(timeIntervalSince1970: 1000)
        var now = closed
        core.wallClock = { now }
        core.bus.addSink { event, data in
            guard event == .windowDestroyed,
                case .object(let payload) = data,
                payload["window_id"] == .number(11)
            else { return }
            now += 1
        }
        core.quitApp(Self.quitter)
        #expect(now > closed)
        #expect(try #require(core.desktopYield.emptied).at == closed)
    }

    /// The owed Space's own focus quits too, and that Space is not in
    /// front, so nothing else would hand its focus on. The successor's
    /// close loses the focus as well, which one return answers.
    @Test(
        "a delayed close's return lands once, on a window that stays",
        arguments: [true, false]
    )
    func owedReturnSkipsTheDead(hasSurvivor: Bool) {
        let (fx, core, log) = owedQuit(hasSurvivor: hasSurvivor)
        let bystander = fx.addBystander(core)
        core.quitApp(fx.app)
        #expect(log.has("return owed in space 1"))
        let raised = log.lines.filter {
            $0.hasPrefix("close-return: raising")
        }
        let landed = hasSurvivor ? WindowID(9) : bystander
        #expect(raised == ["close-return: raising w\(landed.raw)"])
        #expect(
            core.state.workspaces.activeSpace == (hasSurvivor ? "1" : "2")
        )
    }

    @Test("a Space a handler shows during the quit outranks the return")
    func owedReturnLapses() {
        let (fx, core, log) = owedQuit(hasSurvivor: true)
        core.bus.addSink { [weak core] event, data in
            guard event == .windowDestroyed,
                case .object(let payload) = data,
                payload["window_id"]
                    == .number(Double(fx.successor.raw))
            else { return }
            core?.state.workspaces.activate("3")
        }
        core.quitApp(fx.app)
        #expect(log.has("return owed in space 1"))
        #expect(core.state.workspaces.activeSpace == "3")
    }

    /// A delayed close whose Space's fallback quits with it.
    private func owedQuit(
        hasSurvivor: Bool
    ) -> (DelayedCloseFixture, KiwiCore, DelayedCloseFixture.Log) {
        let fx = DelayedCloseFixture()
        let (core, log) = fx.makeCore()
        add(UInt32(fx.fallback.raw), pid: fx.app, to: "1", in: core)
        if hasSurvivor { add(9, pid: fx.other, to: "1", in: core) }
        core.state.workspaces.focus(fx.fallback, in: "1")
        core.state.workspaces.focus(fx.closing, in: "1")
        fx.refuse(core)
        fx.keySuccessor(core)
        return (fx, core, log)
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
