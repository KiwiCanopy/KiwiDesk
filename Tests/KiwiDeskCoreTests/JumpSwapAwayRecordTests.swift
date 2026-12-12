import Foundation
import Testing

@testable import KiwiDeskCore

/// The away window's departure record across a #2884 swap that is
/// not paid whole: taken ahead of the hop, it ends through the
/// retire's promotion wherever no departure trades it, so the
/// holder of a break it handed keeps that break by right (#1387).
/// The record hands its break to window 9, away and parked handed.
@Suite("KiwiHub swap's traded record when unpaid (#2884)", .serialized)
@MainActor
struct JumpSwapAwayRecordTests {
    private let desk = SwapAwayDesk()
    private let holder = WindowID(9)

    private func parkHanding(_ core: KiwiCore) {
        desk.park(core)
        core.state.departedSlots[desk.away] = .init(
            rank: 0,
            trackBreak: .head,
            handedTo: holder
        )
        core.state.departedSlots[holder] = .init(
            rank: 1,
            trackBreak: .handed
        )
    }

    private func promoted(_ core: KiwiCore) -> Bool {
        core.state.departedSlots[holder]?.trackBreak == .head
    }

    /// Yours refused after the hop — here the window is no longer
    /// tracked — leaves a plain Move here: no slot, no trade, cued,
    /// and the record retired as the hop alone would retire it.
    @Test("a refused Desktop move leaves a plain Move here")
    func refusedMoveIsAMoveHere() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        parkHanding(core)
        var lines: [String] = []
        core.onLog = { lines.append($0) }
        let mine = desk.mine
        SwapAwayBridge.onMove = {
            MainActor.assumeIsolated {
                _ = core.state.windows.remove(mine)
            }
        }
        core.swapHere(.window(desk.away))
        #expect(SwapAwayBridge.moves.map(\.0) == [[7]])
        #expect(core.jump.owed?.window == desk.away)
        #expect(core.jump.owed?.slot == nil)
        #expect(core.pendingSpace.trade(of: mine) == nil)
        #expect(core.state.departedSlots[desk.away] == nil)
        #expect(promoted(core))
        #expect(lines.contains { $0.contains("w2 did not leave") })
    }

    /// A departure past the name's bound pays nothing: the trade
    /// it carried ends at the claim.
    @Test("an expired claim retires the traded record")
    func expiredClaimRetires() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        parkHanding(core)
        core.swapHere(.window(desk.away))
        #expect(!promoted(core))
        // The same name and trade, recorded past the bound.
        guard let trade = core.pendingSpace.trade(of: desk.mine) else {
            Issue.record("no trade carried")
            return
        }
        core.pendingSpace.record(desk.mine, space: "2", at: .distantPast)
        core.pendingSpace.carry(trade, to: desk.mine)
        desk.depart(core)
        // Yours keeps its own record: nothing was traded.
        #expect(core.state.departedSlots[desk.mine]?.rank == 1)
        #expect(promoted(core))
    }

    /// Yours minimized rather than departed: the redirect refuses,
    /// and the trade ends there.
    @Test("a minimize instead of a departure retires the record")
    func minimizeRetires() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        parkHanding(core)
        core.swapHere(.window(desk.away))
        core.handle(.windowDestroyed(desk.mine, wasMinimized: true))
        #expect(promoted(core))
    }

    /// A second Desktop move of yours re-records the name; the
    /// trade the first carried ends at the overwrite.
    @Test("a second Desktop move retires the first trade")
    func overwriteRetires() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        parkHanding(core)
        core.swapHere(.window(desk.away))
        _ = core.execute(
            "move_to_desktop",
            args: [.number(2), .string("2"), .number(Double(2))]
        )
        #expect(core.pendingSpace.trade(of: desk.mine) == nil)
        #expect(promoted(core))
    }

    /// Their Space laid out off its Desktop's screen: yours could
    /// not land there, so the row says so and nothing moves.
    @Test("a Space off its Desktop's screen is refused by name")
    func otherScreenIsRefused() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        desk.park(core, in: "5")
        #expect(core.swapRefusal(.window(desk.away)) == .otherScreen)
        core.swapHere(.window(desk.away))
        #expect(SwapAwayBridge.moves.isEmpty)
        #expect(core.state.departedSlots[desk.away]?.rank == 0)
    }
}
