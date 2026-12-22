import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

// MARK: - Bridge fakes (the resolver seam, never the machine)

private enum SwapAwayBridge {
    nonisolated(unsafe) static var moves: [([UInt32], UInt64)] = []
    /// Runs after each move, on the caller's (main) thread.
    nonisolated(unsafe) static var onMove: (() -> Void)?
}

private final class SwapAwayFakePlistArrayResult: NSObject {
    @objc let propertyListArray: [[String: Any]]
    init(propertyListArray: [[String: Any]]) {
        self.propertyListArray = propertyListArray
    }
}

private final class SwapAwayFakeCopyManagedDisplaySpaces: NSObject {
    @objc override init() {}
    @objc func performWithWMBridgeDelegate() -> AnyObject? {
        SwapAwayFakePlistArrayResult(propertyListArray: [["Spaces": []]])
    }
}

private final class SwapAwayFakeMoveWindows: NSObject {
    private let windows: [NSNumber]
    private let space: UInt64

    @objc(initWithWindows:spaceID:)
    init(windows: [NSNumber], spaceID: UInt64) {
        self.windows = windows
        space = spaceID
    }

    @objc func performWithWMBridgeDelegate() {
        SwapAwayBridge.moves.append((windows.map(\.uint32Value), space))
        SwapAwayBridge.onMove?()
    }
}

private let swapAwayBridgeClasses: [String: AnyClass] = [
    "CopyManagedDisplaySpacesOperation":
        SwapAwayFakeCopyManagedDisplaySpaces.self,
    "MoveWindowsToManagedSpaceOperation": SwapAwayFakeMoveWindows.self,
]

// MARK: - Desk

/// The #2884 swap's desk, a private copy per suite (tests.md).
/// Topology: the #888 fixture, Desktop 1 (id 10) shown and Desktop
/// 2 (id 11) hidden on screen 1, which lays out Spaces 1 and 2.
/// Yours is window 2, the middle of 1 2 3 in Space 1; the away
/// window 7 is on Desktop 2, remembered in Space 2 at rank 0.
@MainActor
private struct SwapAwayDesk {
    let pid: pid_t = 900_210
    let bundle = "app.test.swap"
    let away = WindowID(7)
    let mine = WindowID(2)

    func makeCore(bridge: Bool = true) -> KiwiCore {
        SwapAwayBridge.moves = []
        SwapAwayBridge.onMove = nil
        WMBridge.classResolverOverride =
            bridge ? { swapAwayBridgeClasses[$0] } : { _ in nil }
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedActiveSpace = 10
        pinTwoDisplays(core)
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1440, height: 875)
        }
        for (id, name) in [(1, "A"), (2, "B")] {
            core.state.workspaces.upsertDisplay(
                Display(id: DisplayID(UInt32(id)), name: name, frame: .zero)
            )
        }
        for space: SpaceID in ["1", "2", "5"] {
            core.state.workspaces.ensureSpace(space)
        }
        core.state.workspaces.assign("1", to: DisplayID(1))
        core.state.workspaces.assign("2", to: DisplayID(1))
        core.state.workspaces.assign("5", to: DisplayID(2))
        core.state.workspaces.activate("1")
        for id: UInt32 in [1, 2, 3] {
            core.state.windows.upsert(window(id))
            core.state.workspaces.add(WindowID(id), to: "1")
        }
        core.state.workspaces.focus(mine, in: "1")
        return core
    }

    func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(
            id: WindowID(id),
            pid: pid,
            appName: "Swap",
            appBundleID: bundle,
            title: "W\(id)"
        )
    }

    func teardown() {
        SwapAwayBridge.onMove = nil
        WMBridge.classResolverOverride = nil
        resetAuthorityOverrides()
    }

    /// Window 7 up on Desktop 2, remembered in `space` at rank 0 —
    /// not yours's 1, so a test tells the two records apart.
    func park(_ core: KiwiCore, in space: SpaceID = "2") {
        core.state.awayWindows[away] = AwayWindow(
            id: away,
            pid: pid,
            appName: "Swap",
            appBundleID: bundle,
            nativeSpace: 11
        )
        core.state.rememberedSpaces[away] = .departed(space)
        core.state.departedSlots[away] = .init(rank: 0)
        let entry = DesktopCensus.Host(space: 11, pid: pid, isUp: true)
        core.desktopMemory.readCensus = { spaces in
            DesktopCensus(
                hosts: [WindowID(7): entry],
                shown: Set(spaces.filter(\.isCurrent).map(\.id))
            )
        }
    }

    func members(_ core: KiwiCore) -> [UInt32] {
        core.state.workspaces["1"]?.windows.map(\.raw) ?? []
    }

    func depart(_ core: KiwiCore) {
        core.handle(.windowDestroyed(mine, wasMinimized: false))
    }

    func arrive(_ core: KiwiCore) {
        core.handle(.windowCreated(window(7)))
    }
}

// MARK: - Suite

/// What a #2884 swap refuses, and the away window's departure
/// record across a swap that is not paid whole: taken ahead of
/// the hop, it ends through the retire's promotion wherever no
/// departure trades it, so the holder of a break it handed keeps
/// that break by right (#1387).
/// The record hands its break to window 9, away and parked handed.
@Suite("KiwiHub swap refusals and unpaid records (#2884)", .serialized)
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

    @Test("an unfiled away window is refused and nothing moves")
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

    @Test("an away float or a float of yours is refused")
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
