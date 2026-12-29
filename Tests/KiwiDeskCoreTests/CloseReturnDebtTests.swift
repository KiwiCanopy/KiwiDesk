import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Which of a fold's lost focuses is handed on (#4433): a delayed
/// close's (#2002) ahead of the last plain one, and neither where the
/// user or a Desktop switch moved on meanwhile.
@Suite("A fold's close-return debts (#4433)", .serialized)
@MainActor
struct CloseReturnDebtTests {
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

    /// The same Space stays in front, so only the command tells.
    @Test("a focus a handler commands during the quit outranks it too")
    func commandedFocusLapses() {
        let (fx, core, log) = owedQuit(hasSurvivor: true)
        _ = fx.addBystander(core)
        core.bus.addSink { [weak core] event, data in
            guard event == .windowDestroyed,
                case .object(let payload) = data,
                payload["window_id"]
                    == .number(Double(fx.successor.raw))
            else { return }
            core?.eventLoop.lastCommandedFocus = .now
        }
        core.quitApp(fx.app)
        #expect(log.has("return owed in space 1"))
        #expect(core.state.workspaces.activeSpace == "2")
    }

    /// The pass retires an emptied held Space, so the Space in front
    /// changes with no act of anyone's.
    @Test("a Space the pass retired is no reason to lapse")
    func retiredFrontStillReturns() {
        let fx = DelayedCloseFixture()
        let (core, _) = fx.makeCore()
        var debts = CloseReturnDebts()
        debts.note(owed(front: "2"))
        core.payCloseReturns(debts)
        #expect(core.state.workspaces.activeSpace == "1")
        debts = CloseReturnDebts()
        debts.note(owed(front: "gone"))
        core.payCloseReturns(debts)
        #expect(core.state.workspaces.activeSpace == "3")
    }

    private func owed(front: SpaceID) -> CloseReturnDebt {
        CloseReturnDebt(
            pid: nil,
            owedSpace: "3",
            ownSwitch: nil,
            ahead: nil,
            closedAt: Date(),
            mark: .now,
            front: front
        )
    }

    /// The first close picks a window that then leaves with its
    /// Desktop, whose own loss is macOS's to answer (#1345).
    @Test("a later loss that stands down ends the earlier return")
    func laterStandDownDecides() {
        let core = makeTestCore()
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.activate("1")
        for id: UInt32 in 1...3 { add(id, pid: 60, to: "1", in: core) }
        core.state.workspaces.focus(WindowID(1), in: "1")
        var raised = 0
        core.onLog = {
            if $0.hasPrefix("close-return: raising") { raised += 1 }
        }
        defer { core.eventLoop.eagerDepartureInFlight = nil }
        core.foldingResync(.desktopResync) {
            core.handle(.windowDestroyed(WindowID(1), wasMinimized: false))
            #expect(core.resyncFold?.closeReturns.plain != nil)
            guard let next = core.focusedWindowID else { return }
            core.eventLoop.eagerDepartureInFlight = (next, 0)
            core.handle(.windowDestroyed(next, wasMinimized: false))
        }
        #expect(core.state.windows.all.count == 1)
        #expect(raised == 0)
    }
}
