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
        #expect(core.jump.owed?.slot == .leftForDesktop(holder: desk.mine))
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

    /// The hop goes first: refused, nothing moves, the away window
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
}
