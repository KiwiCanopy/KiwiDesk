import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

// MARK: - Bridge fakes (the resolver seam, never the machine)

private enum Bridge {
    nonisolated(unsafe) static var moves: [([UInt32], UInt64)] = []
}

private final class FakePlistArrayResult: NSObject {
    @objc let propertyListArray: [[String: Any]]
    init(propertyListArray: [[String: Any]]) {
        self.propertyListArray = propertyListArray
    }
}

private final class FakeCopyManagedDisplaySpaces: NSObject {
    @objc override init() {}
    @objc func performWithWMBridgeDelegate() -> AnyObject? {
        FakePlistArrayResult(propertyListArray: [["Spaces": []]])
    }
}

private final class FakeMoveWindows: NSObject {
    private let windows: [NSNumber]
    private let space: UInt64

    @objc(initWithWindows:spaceID:)
    init(windows: [NSNumber], spaceID: UInt64) {
        self.windows = windows
        space = spaceID
    }

    @objc func performWithWMBridgeDelegate() {
        Bridge.moves.append((windows.map(\.uint32Value), space))
    }
}

private let bridgeClasses: [String: AnyClass] = [
    "CopyManagedDisplaySpacesOperation":
        FakeCopyManagedDisplaySpaces.self,
    "MoveWindowsToManagedSpaceOperation": FakeMoveWindows.self,
]

// MARK: - Suite

/// KiwiHub's Swap here with a window on a hidden Desktop (#2884),
/// through the real verb, the gone handler and the arrival fold.
/// Topology: the #888 fixture, Desktop 1 (id 10) shown and Desktop
/// 2 (id 11) hidden on screen 1, which lays out Spaces 1 and 2.
/// Yours is window 2, the middle of 1 2 3 in Space 1; the away
/// window 7 is on Desktop 2, remembered in Space 2 at rank 1.
@Suite("KiwiHub Swap here with a hidden Desktop (#2884)", .serialized)
@MainActor
struct JumpSwapAwayTests {
    private let pid: pid_t = 900_210
    private let bundle = "app.test.swap"
    private let away = WindowID(7)
    private let mine = WindowID(2)

    private func makeCore(bridge: Bool = true) -> KiwiCore {
        Bridge.moves = []
        NativeSpaces.spacesOverride = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        NativeSpaces.activeSpaceIDOverride = 10
        pinTwoDisplays()
        WMBridge.classResolverOverride =
            bridge ? { bridgeClasses[$0] } : nil
        let core = makeTestCore()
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

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(
            id: WindowID(id),
            pid: pid,
            appName: "Swap",
            appBundleID: bundle,
            title: "W\(id)"
        )
    }

    private func teardown() {
        WMBridge.classResolverOverride = nil
        resetAuthorityOverrides()
    }

    /// Window 7 up on Desktop 2, remembered in `space` at rank 1.
    private func park(_ core: KiwiCore, in space: SpaceID = "2") {
        core.state.awayWindows[away] = AwayWindow(
            id: away,
            pid: pid,
            appName: "Swap",
            appBundleID: bundle,
            nativeSpace: 11
        )
        core.state.rememberedSpaces[away] = .departed(space)
        core.state.departedSlots[away] = .init(rank: 1)
        let entry = DesktopCensus.Host(space: 11, pid: pid, isUp: true)
        core.desktopMemory.readCensus = { spaces in
            DesktopCensus(
                hosts: [WindowID(7): entry],
                shown: Set(spaces.filter(\.isCurrent).map(\.id))
            )
        }
    }

    private func members(_ core: KiwiCore) -> [UInt32] {
        core.state.workspaces["1"]?.windows.map(\.raw) ?? []
    }

    private func depart(_ core: KiwiCore) {
        core.handle(.windowDestroyed(mine, wasMinimized: false))
    }

    private func arrive(_ core: KiwiCore) {
        core.handle(.windowCreated(window(7)))
    }

    @Test("yours leaves for its Desktop and it hops into your slot")
    func tradesBothHalves() {
        let core = makeCore()
        defer { teardown() }
        park(core)
        #expect(core.swapRefusal(.window(away)) == nil)
        core.swapHere(.window(away))
        #expect(Bridge.moves.map(\.0) == [[2], [7]])
        #expect(Bridge.moves.map(\.1) == [11, 10])
        #expect(core.jump.owed?.slot == .init(holder: mine, index: 1))
        depart(core)
        #expect(core.state.rememberedSpace(of: mine) == "2")
        #expect(core.state.departedSlots[mine]?.rank == 1)
        arrive(core)
        #expect(members(core) == [1, 7, 3])
        #expect(core.state.workspaces.lastFocused == away)
    }

    /// The hop may land before yours departs: it is seated at
    /// yours, which then leaves it the slot.
    @Test("an arrival ahead of your departure takes your slot")
    func arrivalBeforeDeparture() {
        let core = makeCore()
        defer { teardown() }
        park(core)
        core.swapHere(.window(away))
        arrive(core)
        #expect(members(core) == [1, 7, 2, 3])
        depart(core)
        #expect(members(core) == [1, 7, 3])
    }

    /// Spaces are shared across Desktops: remembered in yours, the
    /// trade is a Desktop exchange with traded ranks in one Space.
    @Test("a trade inside one Space exchanges Desktops and ranks")
    func sharedSpaceTrades() {
        let core = makeCore()
        defer { teardown() }
        park(core, in: "1")
        core.swapHere(.window(away))
        #expect(Bridge.moves.map(\.1) == [11, 10])
        #expect(core.state.departedSlots[away] == nil)
        depart(core)
        #expect(core.state.rememberedSpace(of: mine) == "1")
        #expect(core.state.departedSlots[mine]?.rank == 1)
        arrive(core)
        #expect(members(core) == [1, 7, 3])
    }

    /// A hop refused after yours left — here a census that stops
    /// answering — leaves yours bound for their Space at their
    /// rank, the away window untouched, and a cue.
    @Test("a hop refused after yours left is cued, not silent")
    func refusedHopIsCued() {
        let core = makeCore()
        defer { teardown() }
        park(core)
        var lines: [String] = []
        core.onLog = { lines.append($0) }
        let census = core.desktopMemory.readCensus
        core.desktopMemory.readCensus = { spaces in
            Bridge.moves.isEmpty ? census(spaces) : nil
        }
        core.swapHere(.window(away))
        #expect(Bridge.moves.map(\.0) == [[2]])
        #expect(core.jump.owed == nil)
        #expect(core.state.rememberedSpaces[away] == .departed("2"))
        #expect(core.state.departedSlots[away]?.rank == 1)
        #expect(core.pendingSpace.rank(of: mine) == 1)
        #expect(lines.contains { $0.contains("w7 did not hop") })
        let cue = WindowActionRefusal.cannotSwapHiddenDesktop.logReason
        #expect(lines.contains { $0.contains(cue) })
    }

    /// The control: Move here hops the same window to the end of
    /// the row, so the seat above is the swap's alone.
    @Test("Move here's hop takes no slot")
    func moveHereTakesNoSlot() {
        let core = makeCore()
        defer { teardown() }
        park(core)
        #expect(core.moveHere(.window(away)))
        #expect(core.jump.owed?.slot == nil)
        arrive(core)
        #expect(members(core).firstIndex(of: 7) != 1)
    }

    @Test("an unfiled away window is refused and nothing moves")
    func unfiledIsRefused() {
        let core = makeCore()
        defer { teardown() }
        park(core)
        core.state.rememberedSpaces[away] = nil
        #expect(core.swapRefusal(.window(away)) == .unfiled)
        core.swapHere(.window(away))
        #expect(Bridge.moves.isEmpty)
        #expect(core.jump.owed == nil)
    }

    @Test("an away float or a float of yours is refused")
    func floatsAreRefused() {
        let core = makeCore()
        defer { teardown() }
        park(core)
        core.state.keptIntents[away] = .init(
            pid: pid,
            parked: .init(floating: true)
        )
        #expect(core.swapRefusal(.window(away)) == .floating)
        core.state.keptIntents[away] = nil
        core.state.windows.setFloating(mine, true)
        #expect(core.swapRefusal(.window(away)) == .yoursFloating)
        core.swapHere(.window(away))
        #expect(Bridge.moves.isEmpty)
        #expect(core.state.workspaces.space(of: mine) == "1")
    }

    /// No bridge reaches the Desktop: the row keeps its Desktop's
    /// name, and the pick moves nothing.
    @Test("without the Desktop bridge the row names its Desktop")
    func noBridgeIsRefused() {
        let core = makeCore(bridge: false)
        defer { teardown() }
        park(core)
        #expect(core.swapRefusal(.window(away)) == .otherDesktop(2))
        core.swapHere(.window(away))
        #expect(core.jump.owed == nil)
        #expect(core.state.workspaces.space(of: mine) == "1")
    }
}
