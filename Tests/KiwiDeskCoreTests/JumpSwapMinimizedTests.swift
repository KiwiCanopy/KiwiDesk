import ApplicationServices
import Foundation
import Testing

@testable import KiwiDeskCore

/// KiwiHub's Swap here with a minimized window (#2884 ▸ Ruling):
/// the two trade states, and no outcome is a half-swap. Space 1
/// holds 1 2 3 with 2 focused (yours); 7 was minimized from
/// Space 2. `makeTestCore` runs the trade's second half at once;
/// `tradesStates` queues it past the arrival handler, as live.
@Suite("KiwiHub swap with a minimized window (#2884)", .serialized)
@MainActor
struct JumpSwapMinimizedTests {
    private let pid: pid_t = 900_310
    private let bundle = "app.test.notes"
    private let start = Date(timeIntervalSince1970: 1_000_000)

    @MainActor
    private final class Calls {
        var lines: [String] = []
        var minimizes: [WindowID] = []
        var refuseMinimize = false
    }

    private func makeCore(_ calls: Calls) -> KiwiCore {
        let core = makeTestCore()
        for space in ["1", "2"] {
            core.state.workspaces.ensureSpace(SpaceID(space))
        }
        core.state.workspaces.activate("1")
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1600, height: 900)
        }
        core.wallClock = { self.start }
        core.onLog = { [calls] in calls.lines.append($0) }
        core.openOrFocus.deminiaturize = { [calls] in
            calls.lines.append("restore \($1.raw)")
        }
        core.openOrFocus.activate = { [calls] in
            calls.lines.append("activate \($0)")
        }
        core.openOrFocus.miniaturize = { [calls] id, _ in
            calls.minimizes.append(id)
            return !calls.refuseMinimize
        }
        for id in [1, 2, 3] { track(core, UInt32(id), in: "1") }
        track(core, 7, in: "2")
        core.state.workspaces.focus(WindowID(2), in: "1")
        minimize(core, 7)
        return core
    }

    private func track(_ core: KiwiCore, _ id: UInt32, in space: String) {
        let window = ManagedWindow(
            id: WindowID(id),
            pid: pid,
            appName: "Notes",
            appBundleID: bundle
        )
        core.state.apply(.windowCreated(window))
        core.state.workspaces.add(WindowID(id), to: SpaceID(space))
    }

    private func track(
        _ core: KiwiCore,
        _ id: UInt32,
        in space: String,
        sticky: StickyScope
    ) {
        track(core, id, in: space)
        core.state.windows.setSticky(WindowID(id), sticky)
    }

    private func minimize(_ core: KiwiCore, _ id: UInt32) {
        var effects = AppliedEffects()
        core.state.applyWindowDestroyed(
            WindowID(id),
            wasMinimized: true,
            effects: &effects
        )
    }

    private func arrive(_ core: KiwiCore, _ id: UInt32) {
        core.handle(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(id),
                    pid: pid,
                    appName: "Notes",
                    appBundleID: bundle
                )
            )
        )
    }

    private func members(_ core: KiwiCore, _ space: String) -> [UInt32] {
        core.state.workspaces[SpaceID(space)]?.windows.map(\.raw) ?? []
    }

    private func minimizedIDs(_ core: KiwiCore) -> [UInt32] {
        core.state.minimizeOrder.map(\.id.raw)
    }

    @Test("the minimized window takes your slot and yours minimizes")
    func tradesStates() {
        let calls = Calls()
        let core = makeCore(calls)
        var queued: [@MainActor () -> Void] = []
        core.jump.afterArrival = { queued.append($0) }
        // A step ahead of the swap, for undo to come back to.
        #expect(core.execute("swap", args: [.string("left")]).isSuccess)
        #expect(members(core, "1") == [2, 1, 3])
        core.swapHere(.window(WindowID(7)))
        #expect(calls.lines.contains("restore 7"))
        #expect(calls.lines.contains("activate \(pid)"))
        #expect(
            core.jump.owed?.minimizes == WindowID(2)
        )
        // Nothing of yours is touched before the arrival.
        #expect(calls.minimizes.isEmpty)
        #expect(members(core, "1") == [2, 1, 3])
        arrive(core, 7)
        // The second half waits for the arrival handler to end,
        // which has already handed the focus to the arrival.
        #expect(calls.minimizes.isEmpty)
        #expect(queued.count == 1)
        #expect(core.state.workspaces.lastFocused == WindowID(7))
        core.tiler.placements.forget(WindowID(7))
        queued.forEach { $0() }
        #expect(calls.minimizes == [WindowID(2)])
        #expect(members(core, "1") == [7, 2, 1, 3])
        // The seat is laid out by its own retile: 7 is sent the
        // slot it now holds.
        let slot = core.tiler.calculatedFrames(state: core.state)
        #expect(slot[WindowID(7)] != nil)
        #expect(core.tiler.placements.recent(WindowID(7)) == slot[WindowID(7)])
        // The seat is a recorded step until yours's report lands.
        #expect(core.execute("undo_layout").isSuccess)
        #expect(members(core, "1") == [2, 7, 1, 3])
        #expect(core.execute("redo_layout").isSuccess)
        #expect(members(core, "1") == [7, 2, 1, 3])
        // macOS reports yours minimized: the destroy fold files it
        // and rebases the history as for a close (#3878), so the
        // seat's step goes and undo takes back the step before it.
        core.handle(.windowDestroyed(WindowID(2), wasMinimized: true))
        #expect(members(core, "1") == [7, 1, 3])
        #expect(minimizedIDs(core) == [2])
        #expect(core.state.workspaces["1"]?.focused == WindowID(7))
        // The swap's before took 7 in beside yours, as it arrived.
        #expect(core.execute("undo_layout").isSuccess)
        #expect(members(core, "1") == [1, 7, 3])
    }

    @Test("a refused minimize seats nothing: a plain Move here")
    func refusedMinimizeIsAMoveHere() {
        let calls = Calls()
        calls.refuseMinimize = true
        let core = makeCore(calls)
        core.swapHere(.window(WindowID(7)))
        arrive(core, 7)
        #expect(calls.minimizes == [WindowID(2)])
        // Where the arrival placed it, beside yours: not your slot.
        #expect(members(core, "1") == [1, 2, 7, 3])
        #expect(
            calls.lines.contains {
                $0.contains("plain Move here — w2 did not minimize")
            }
        )
    }

    @Test("yours minimized meanwhile: nothing is written")
    func holderGoneWritesNothing() {
        let calls = Calls()
        let core = makeCore(calls)
        core.swapHere(.window(WindowID(7)))
        minimize(core, 2)
        arrive(core, 7)
        #expect(calls.minimizes.isEmpty)
        #expect(members(core, "1") == [1, 3, 7])
    }

    @Test("yours moved to another Space meanwhile: nothing is written")
    func holderMovedWritesNothing() {
        let calls = Calls()
        let core = makeCore(calls)
        core.swapHere(.window(WindowID(7)))
        core.state.workspaces.remove(WindowID(2))
        core.state.workspaces.add(WindowID(2), to: "2")
        arrive(core, 7)
        #expect(calls.minimizes.isEmpty)
        // Where the arrival placed it, never seated.
        #expect(members(core, "1") == [1, 3, 7])
        #expect(members(core, "2") == [2])
    }

    @Test("an arrival filed outside your Space trades nothing")
    func arrivalElsewhereTradesNothing() {
        let calls = Calls()
        let core = makeCore(calls)
        var queued: [@MainActor () -> Void] = []
        core.jump.afterArrival = { queued.append($0) }
        core.swapHere(.window(WindowID(7)))
        arrive(core, 7)
        core.state.workspaces.remove(WindowID(7))
        core.state.workspaces.add(WindowID(7), to: "2")
        queued.forEach { $0() }
        #expect(queued.count == 1)
        #expect(calls.minimizes.isEmpty)
        #expect(members(core, "1") == [1, 2, 3])
        #expect(
            calls.lines.contains { $0.contains("landed outside space 1") }
        )
    }

    @Test("an arrival past the bound trades nothing")
    func lateArrivalTradesNothing() {
        let calls = Calls()
        let core = makeCore(calls)
        core.swapHere(.window(WindowID(7)))
        core.wallClock = {
            self.start.addingTimeInterval(FollowFocusIntent.drainWindow)
        }
        arrive(core, 7)
        #expect(calls.minimizes.isEmpty)
        #expect(members(core, "1") == [1, 2, 7, 3])
    }

    /// The trade is the filing: it is paid where the focus stands
    /// down (#2883).
    @Test("a focus that stands down still trades")
    func stoodDownFocusStillTrades() {
        let calls = Calls()
        let core = makeCore(calls)
        core.swapHere(.window(WindowID(7)))
        core.state.workspaces.activate("2")
        arrive(core, 7)
        #expect(calls.minimizes == [WindowID(2)])
        #expect(members(core, "1") == [1, 7, 2, 3])
    }

    /// A float the detection guess catches at the arrival, or one
    /// of yours floated meanwhile, holds no slot: re-checked when
    /// the second half runs.
    @Test(
        "a float on either side at the arrival keeps yours",
        arguments: [UInt32(7), UInt32(2)]
    )
    func floatAtArrivalKeepsYours(_ floated: UInt32) {
        let calls = Calls()
        let core = makeCore(calls)
        var queued: [@MainActor () -> Void] = []
        core.jump.afterArrival = { queued.append($0) }
        core.swapHere(.window(WindowID(7)))
        arrive(core, 7)
        let before = members(core, "1")
        core.state.windows.setFloating(WindowID(floated), true)
        queued.forEach { $0() }
        #expect(queued.count == 1)
        #expect(calls.minimizes.isEmpty)
        #expect(members(core, "1") == before)
        let reason = floated == 7 ? "it floats on its arrival" : "w2 floats"
        #expect(calls.lines.contains { $0.hasSuffix(reason) })
    }

    @Test("the row and the press refuse a floating window of yours")
    func floatingPartnerIsRefused() {
        let calls = Calls()
        let core = makeCore(calls)
        core.state.windows.setFloating(WindowID(2), true)
        #expect(
            core.swapRefusal(.window(WindowID(7))) == .yoursFloating
        )
        let row = core.jumpEntries().first {
            $0.target == .window(WindowID(7))
        }
        #expect(row?.swapBlock == .yoursFloating)
        core.swapHere(.window(WindowID(7)))
        #expect(!calls.lines.contains("restore 7"))
        #expect(core.jump.owed == nil)
    }

    @Test("a float rule on the minimized window refuses it")
    func floatRuleIsRefused() {
        let calls = Calls()
        let core = makeCore(calls)
        core.eventLoop.floatRules = FloatRules([bundle])
        defer { core.eventLoop.floatRules = FloatRules([]) }
        #expect(core.swapRefusal(.window(WindowID(7))) == .floating)
        core.swapHere(.window(WindowID(7)))
        #expect(!calls.lines.contains("restore 7"))
    }

    @Test("a window minimized as a hand float refuses it")
    func keptFloatIsRefused() {
        let core = makeCore(Calls())
        track(core, 8, in: "2")
        core.state.setFloating(WindowID(8), true)
        minimize(core, 8)
        #expect(core.swapRefusal(.window(WindowID(8))) == .floating)
    }

    @Test("a full-screen window of yours refuses first")
    func fullScreenPartnerIsRefused() {
        let calls = Calls()
        let core = makeCore(calls)
        core.state.windows.setFullscreen(WindowID(2), true)
        #expect(
            core.swapRefusal(.window(WindowID(7))) == .yoursFullScreen
        )
    }

    @Test("with no window here the row refuses")
    func nothingHereIsRefused() {
        let calls = Calls()
        let core = makeCore(calls)
        for id: UInt32 in [1, 2, 3] {
            core.state.workspaces.remove(WindowID(id))
        }
        #expect(core.swapRefusal(.window(WindowID(7))) == .nothingHere)
    }

    @Test("the minimized row swaps where the press would")
    func rowSwaps() {
        let calls = Calls()
        let core = makeCore(calls)
        let row = core.jumpEntries().first {
            $0.target == .window(WindowID(7))
        }
        #expect(row?.swapsHere == true)
    }

    @Test("a native-tab re-key of yours keeps the slot")
    func rekeyFollowsTheHolder() {
        let calls = Calls()
        let core = makeCore(calls)
        core.swapHere(.window(WindowID(7)))
        core.jump.rekey(old: WindowID(2), new: WindowID(12))
        #expect(
            core.jump.owed?.minimizes == WindowID(12)
        )
        #expect(core.jump.owed?.window == WindowID(7))
    }
}
