import Foundation
import Testing

@testable import KiwiDeskCore

/// KiwiHub's Swap here with a window on a hidden Desktop (#2884),
/// through the real verb, the gone handler and the arrival fold, on
/// `SwapAwayDesk`.
@Suite("KiwiHub Swap here with a hidden Desktop (#2884)", .serialized)
@MainActor
struct JumpSwapAwayTests {
    private let desk = SwapAwayDesk()

    @Test("it hops into your slot and yours leaves for its Desktop")
    func tradesBothHalves() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        desk.park(core)
        #expect(core.swapRefusal(.window(desk.away)) == nil)
        core.swapHere(.window(desk.away))
        #expect(SwapAwayBridge.moves.map(\.0) == [[7], [2]])
        #expect(SwapAwayBridge.moves.map(\.1) == [10, 11])
        #expect(core.jump.owed?.slot == .init(holder: desk.mine))
        desk.depart(core)
        #expect(core.state.rememberedSpace(of: desk.mine) == "2")
        #expect(core.state.departedSlots[desk.mine]?.rank == 0)
        // Yours handed its own record on: the hop returns into it.
        #expect(core.state.departedSlots[desk.away]?.rank == 1)
        desk.arrive(core)
        #expect(desk.members(core) == [1, 7, 3])
        #expect(core.state.workspaces.lastFocused == desk.away)
    }

    /// The hop may land before yours departs: it is seated in
    /// yours's slot, which then leaves nothing behind.
    @Test("an arrival ahead of your departure takes your slot")
    func arrivalBeforeDeparture() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        desk.park(core)
        core.swapHere(.window(desk.away))
        desk.arrive(core)
        #expect(desk.members(core) == [1, 7, 2, 3])
        desk.depart(core)
        #expect(desk.members(core) == [1, 7, 3])
    }

    /// The slot is the column too: in Track, yours heading the
    /// second column hands it to the hop on either order.
    @Test("the hop takes your column head", arguments: [false, true])
    func takesTheColumnHead(arrivesFirst: Bool) {
        let core = desk.makeCore()
        defer { desk.teardown() }
        desk.park(core)
        core.state.workspaces.setMode("1", .track)
        core.state.workspaces.withSpace("1") {
            $0.trackBreaks = [WindowID(1), desk.mine]
        }
        core.swapHere(.window(desk.away))
        if arrivesFirst { desk.arrive(core) }
        desk.depart(core)
        if !arrivesFirst {
            // Your record, break and all, now waits for the hop.
            let slot = core.state.departedSlots[desk.away]
            #expect(slot?.rank == 1)
            #expect(slot?.trackBreak == .head)
            desk.arrive(core)
        }
        #expect(desk.members(core) == [1, 7, 3])
        #expect(
            core.state.workspaces["1"]?.trackBreaks
                == [WindowID(1), desk.away]
        )
    }

    /// Yours takes their record whole, break provenance and link
    /// included, so it heads their column on its return.
    @Test("yours takes their slot record whole")
    func takesTheirRecordWhole() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        desk.park(core)
        let theirs = StateCoordinator.DepartedSlot(
            rank: 1,
            trackBreak: .head,
            handedTo: WindowID(9)
        )
        core.state.departedSlots[desk.away] = theirs
        core.swapHere(.window(desk.away))
        #expect(core.state.departedSlots[desk.away] == nil)
        desk.depart(core)
        #expect(core.state.departedSlots[desk.mine] == theirs)
        #expect(core.state.departedSlots[desk.away]?.rank == 1)
    }

    /// Spaces are shared across Desktops: remembered in yours, the
    /// trade is a Desktop exchange with traded slots in one Space.
    @Test("a trade inside one Space exchanges Desktops and slots")
    func sharedSpaceTrades() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        desk.park(core, in: "1")
        core.swapHere(.window(desk.away))
        #expect(SwapAwayBridge.moves.map(\.1) == [10, 11])
        desk.depart(core)
        #expect(core.state.rememberedSpace(of: desk.mine) == "1")
        #expect(core.state.departedSlots[desk.mine]?.rank == 0)
        desk.arrive(core)
        #expect(desk.members(core) == [1, 7, 3])
    }

    /// The hop goes first: refused, nothing moves, the desk.away window
    /// keeps its Space and record, and the press is cued.
    @Test("a refused hop moves nothing and is cued")
    func refusedHopMovesNothing() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        desk.park(core)
        WMBridge.classResolverOverride = {
            $0 == "MoveWindowsToManagedSpaceOperation"
                ? nil : swapAwayBridgeClasses[$0]
        }
        var lines: [String] = []
        core.onLog = { lines.append($0) }
        core.swapHere(.window(desk.away))
        #expect(SwapAwayBridge.moves.isEmpty)
        #expect(core.jump.owed == nil)
        #expect(core.pendingSpace.trade(of: desk.mine) == nil)
        #expect(core.state.workspaces.space(of: desk.mine) == "1")
        #expect(core.state.rememberedSpaces[desk.away] == .departed("2"))
        #expect(core.state.departedSlots[desk.away]?.rank == 0)
        #expect(lines.contains { $0.contains("w7 did not hop") })
        let cue = WindowActionRefusal.cannotSwapHiddenDesktop.logReason
        #expect(lines.contains { $0.contains(cue) })
    }

    /// The control: Move here hops the same window to the end of
    /// the row, so the seat above is the swap's alone.
    @Test("Move here's hop takes no slot")
    func moveHereTakesNoSlot() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        desk.park(core)
        #expect(core.moveHere(.window(desk.away)))
        #expect(core.jump.owed?.slot == nil)
        desk.arrive(core)
        #expect(desk.members(core).firstIndex(of: 7) != 1)
    }

    @Test("an unfiled desk.away window is refused and nothing moves")
    func unfiledIsRefused() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        desk.park(core)
        core.state.rememberedSpaces[desk.away] = nil
        #expect(core.swapRefusal(.window(desk.away)) == .unfiled)
        core.swapHere(.window(desk.away))
        #expect(SwapAwayBridge.moves.isEmpty)
        #expect(core.jump.owed == nil)
    }

    @Test("an desk.away float or a float of yours is refused")
    func floatsAreRefused() {
        let core = desk.makeCore()
        defer { desk.teardown() }
        desk.park(core)
        core.state.keptIntents[desk.away] = .init(
            pid: desk.pid,
            parked: .init(floating: true)
        )
        #expect(core.swapRefusal(.window(desk.away)) == .floating)
        core.state.keptIntents[desk.away] = nil
        core.eventLoop.floatRules = FloatRules([desk.bundle])
        #expect(core.swapRefusal(.window(desk.away)) == .floating)
        core.eventLoop.floatRules = FloatRules([])
        core.state.windows.setFloating(desk.mine, true)
        #expect(core.swapRefusal(.window(desk.away)) == .yoursFloating)
        core.swapHere(.window(desk.away))
        #expect(SwapAwayBridge.moves.isEmpty)
        #expect(core.state.workspaces.space(of: desk.mine) == "1")
    }

    /// No bridge reaches the Desktop: the row keeps its Desktop's
    /// name, and the pick moves nothing.
    @Test("without the Desktop bridge the row names its Desktop")
    func noBridgeIsRefused() {
        let core = desk.makeCore(bridge: false)
        defer { desk.teardown() }
        desk.park(core)
        #expect(core.swapRefusal(.window(desk.away)) == .otherDesktop(2))
        core.swapHere(.window(desk.away))
        #expect(core.jump.owed == nil)
        #expect(core.state.workspaces.space(of: desk.mine) == "1")
    }
}
