import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

// MARK: - Bridge fakes (the resolver seam, never the machine)

private enum Bridge {
    /// Every dispatched MOVE, in order — recorded on `perform`,
    /// never on `init`: performed is not applied cuts both ways.
    nonisolated(unsafe) static var moves: [([NSNumber], UInt64)] = []

    static func reset() { moves = [] }

    static func targets(of id: WindowID) -> [UInt64] {
        moves.filter { $0.0 == [NSNumber(value: id.raw)] }.map(\.1)
    }
}

private final class FakePlistArrayResult: NSObject {
    @objc let propertyListArray: [[String: Any]]
    init(propertyListArray: [[String: Any]]) {
        self.propertyListArray = propertyListArray
    }
}

/// The availability probe, answering — the bridge is present.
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
        Bridge.moves.append((windows, space))
    }
}

private let bridgeClasses: [String: AnyClass] = [
    "CopyManagedDisplaySpacesOperation":
        FakeCopyManagedDisplaySpaces.self,
    "MoveWindowsToManagedSpaceOperation": FakeMoveWindows.self,
]

// MARK: - Suite

/// Sticky reach is a CARRY (#1145): at each Desktop switch every
/// enabled sticky window is MOVED to its home screen's current
/// Desktop — eagerly from the switch handler's one snapshot, and
/// again from the settle. Multi-membership is not available
/// (`AddWindowsToSpaces` performs and applies nothing on macOS
/// 26.6.2, os-private-apis-bridge.md), so the move IS the state and
/// there is no ledger to reconcile.
///
/// The #888 fixture: Desktops 1–2 on the main display `UUID-A`
/// (ids 10, 11), 3–4 on `UUID-B` (ids 20, 21); KiwiDesk space
/// "1" on display 1 (A), space "5" on display 2 (B). Windows 1
/// (∞), 2 (📌) and 3 (plain) are homed on A; window 4 (📌) on B.
/// A ∞ window renders on the ACTIVE space (#445), so its carry
/// follows the active space's screen; a 📌 window its home's.
/// Serialized, synchronous bodies — the bridge resolver is
/// process-global (`DesktopCommandTests`' note).
/// WHO sticky reach carries (#1145): the toggle and the per-window
/// pin decide the set, a pin on a window with no sticky scope
/// carries nothing, a native-fullscreen window never travels, the
/// verbs and both profile tails carry at once, and the same set is
/// what the event loop's removal gate reads. WHERE a window is
/// carried is `StickyReachCarryTests`'; the fixture and the bridge
/// fakes are that file's per-file copy (tests.md).
@Suite("Sticky reach carry verdicts (#1145)", .serialized)
@MainActor
struct StickyReachCarryVerdictTests {
    private let w1 = WindowID(1)
    private let w2 = WindowID(2)
    private let w3 = WindowID(3)
    private let w4 = WindowID(4)

    private func makeCore(bridge: Bool = true) -> KiwiCore {
        Bridge.reset()
        WMBridge.classResolverOverride = { name in
            bridge ? bridgeClasses[name] : nil
        }
        let core = makeAuthorityCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedActiveSpace = 10
        pinTwoDisplays(core)
        core.desktopMemory.readActiveSpaceIsUser = { true }
        connectAuthority(
            core,
            [
                authorityDisplay(1, "A"),
                authorityDisplay(2, "B", x: 100),
            ]
        )
        core.state.workspaces.ensureSpace(SpaceID("1"))
        core.state.workspaces.ensureSpace(SpaceID("5"))
        core.state.workspaces.assign(SpaceID("1"), to: DisplayID(1))
        core.state.workspaces.assign(SpaceID("5"), to: DisplayID(2))
        core.state.workspaces.activate(SpaceID("1"))
        for id in [w1, w2, w3, w4] {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(id: id, pid: 1, appName: "App")
                )
            )
        }
        core.state.workspaces.add(w4, to: SpaceID("5"))
        core.state.setSticky(w1, .global)
        core.state.setSticky(w2, .display)
        core.state.setSticky(w4, .display)
        core.tiler.settings.stickyStyle.desktopReach = true
        core.lastDesktop = .number(1)
        core.desktopMemory.lastDisplaySpaces = [
            "UUID-A": 10, "UUID-B": 20,
        ]
        return core
    }

    private func teardown() {
        WMBridge.classResolverOverride = nil
    }

    @Test("the pin and the toggle decide who is carried")
    func verdictGatesTheCarry() {
        let core = makeCore()
        defer { teardown() }
        core.state.stickyReachOverrides[w1] = false
        core.refreshStickyReach()
        #expect(Bridge.targets(of: w1).isEmpty)
        #expect(Bridge.targets(of: w2) == [10])
        Bridge.reset()
        // Toggle off, one pin on: only the pinned window carries.
        core.tiler.settings.stickyStyle.desktopReach = false
        core.state.stickyReachOverrides[w1] = true
        core.refreshStickyReach()
        #expect(Bridge.targets(of: w1) == [10])
        #expect(Bridge.targets(of: w2).isEmpty)
        #expect(Bridge.targets(of: w4).isEmpty)
        // A pin on a window with no sticky scope carries nothing:
        // reach is the Desktop half of sticky, not a scope of
        // its own.
        Bridge.reset()
        core.state.stickyReachOverrides[w3] = true
        core.refreshStickyReach()
        #expect(Bridge.targets(of: w3).isEmpty)
    }

    @Test("reach starts off, and nothing is carried")
    func startsOff() {
        let core = makeCore()
        defer { teardown() }
        core.tiler.settings.stickyStyle = StickyStyle()
        core.refreshStickyReach()
        #expect(Bridge.moves.isEmpty)
        #expect(core.stickyReachCarried().isEmpty)
    }

    /// Out, a pocket window holds the global scope, so the toggle and
    /// a pin set before the mark would each carry it (#4233).
    @Test("a pocket window is never carried, reach on or pinned")
    func pocketWindowStays() {
        let core = makeCore()
        defer { teardown() }
        core.state.stickyReachOverrides[w3] = true
        core.state.markPocketWindow(w3)
        #expect(core.state.windows[w3]?.stickyScope == .global)
        core.refreshStickyReach()
        #expect(Bridge.targets(of: w3).isEmpty)
        #expect(Bridge.targets(of: w1) == [10])
        core.state.pocketWindow(w3)
        Bridge.reset()
        core.refreshStickyReach()
        #expect(Bridge.targets(of: w3).isEmpty)
        #expect(Bridge.targets(of: w1) == [10])
    }

    @Test("a native-fullscreen sticky window is never carried")
    func fullscreenWindowIsNotCarried() {
        let core = makeCore()
        defer { teardown() }
        core.state.apply(
            .windowFullscreenChanged(w1, isFullscreen: true)
        )
        core.refreshStickyReach()
        #expect(Bridge.targets(of: w1).isEmpty)
        #expect(Bridge.targets(of: w2) == [10])
        #expect(!core.eventLoop.carriedWindows().contains(w1))
    }

    @Test("the toggle carries at once; off carries nothing")
    func toggleCarriesNow() {
        let core = makeCore()
        defer { teardown() }
        #expect(
            core.execute(
                "sticky.set_desktop_reach",
                args: [.bool(true)]
            ).isSuccess
        )
        #expect(Bridge.targets(of: w1) == [10])
        #expect(Bridge.targets(of: w4) == [20])
        Bridge.reset()
        #expect(
            core.execute(
                "sticky.set_desktop_reach",
                args: [.bool(false)]
            ).isSuccess
        )
        #expect(Bridge.moves.isEmpty)
    }

    @Test("a profile that turns the toggle on carries at once")
    func profileApplyCarriesNow() {
        let core = makeCore()
        defer { teardown() }
        // An unpinned Space follows main through the load (#3805).
        #expect(
            core.execute(
                "pin_space_to_display",
                args: [.string("5"), .string("B")]
            ).isSuccess
        )
        #expect(
            core.execute("save_profile", args: [.string("Reach")])
                .isSuccess
        )
        core.tiler.settings.stickyStyle.desktopReach = false
        Bridge.reset()
        #expect(
            core.execute("load_profile", args: [.string("Reach")])
                .isSuccess
        )
        #expect(core.tiler.settings.stickyStyle.desktopReach)
        #expect(Bridge.targets(of: w1) == [10])
        #expect(Bridge.targets(of: w4) == [20])
    }

    @Test("a standard layout's apply carries at once too")
    func standardApplyCarriesNow() throws {
        let core = makeCore()
        defer { teardown() }
        // The composed apply is the OTHER profile tail — a preset or
        // the starter seed — and no verb reaches it, so it earns its
        // own drive: a two-screen layout composed for the fixture's
        // displays. Its settings hold reach off (#4233), so the
        // pinned window is the one it carries.
        let sizes = core.state.workspaces.allDisplays.map(\.frame.size)
        let layout = try #require(
            StandardProfiles.all(sizes: sizes).first {
                $0.screenCount == sizes.count
            }
        )
        core.state.stickyReachOverrides[w1] = true
        Bridge.reset()
        _ = try core.applyStandard(layout)
        #expect(!Bridge.targets(of: w1).isEmpty)
        #expect(Bridge.targets(of: w2).isEmpty)
    }

    @Test("the removal gate reads the windows a carry holds in flight")
    func inFlightSetFeedsTheRemovalGate() {
        let core = makeCore()
        defer { teardown() }
        // Sticky and enabled is not enough: nothing is in flight
        // until a pass MOVES it, so a switch alone opens no arm.
        #expect(core.stickyReachCarried() == [w1, w2, w4])
        #expect(core.eventLoop.carriedWindows().isEmpty)
        core.refreshStickyReach()
        #expect(core.eventLoop.carriedWindows() == [w1, w2, w4])
        // A pin flipped off leaves the flight: the gate must not
        // keep a window nothing will carry back.
        core.state.stickyReachOverrides[w1] = false
        #expect(core.eventLoop.carriedWindows() == [w2, w4])
        // And the stamp ages out past the in-flight window.
        core.stickyReachInFlightAt[w2] = Date(
            timeIntervalSinceNow: -KiwiCore.inFlightWindow - 1
        )
        #expect(core.eventLoop.carriedWindows() == [w4])
    }

    @Test("a move the bridge could not dispatch leaves nothing in flight")
    func unperformedMoveIsNotInFlight() {
        let core = makeCore()
        defer { teardown() }
        // The probe answers (the bridge is present) but the move
        // class does not resolve: `moveWindows` answers false and
        // nothing was moved, so the removal gate must not wait on
        // a vanish that cannot come.
        WMBridge.classResolverOverride = { name in
            name == "MoveWindowsToManagedSpaceOperation"
                ? nil : bridgeClasses[name]
        }
        core.refreshStickyReach()
        #expect(Bridge.moves.isEmpty)
        #expect(core.eventLoop.carriedWindows().isEmpty)
    }

    @Test("no bridge, no carry")
    func absentBridgeCarriesNothing() {
        let core = makeCore(bridge: false)
        defer { teardown() }
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 11,
            secondaryCurrent: 20
        )
        core.handleDesktopChange()
        core.desktopSettle(ifStill: core.desktopMemory.lastDesktopSpace)
        #expect(Bridge.moves.isEmpty)
    }
}
