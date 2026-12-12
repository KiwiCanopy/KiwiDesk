import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

// MARK: - Bridge fakes (the resolver seam, never the machine)

enum SwapAwayBridge {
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

let swapAwayBridgeClasses: [String: AnyClass] = [
    "CopyManagedDisplaySpacesOperation":
        SwapAwayFakeCopyManagedDisplaySpaces.self,
    "MoveWindowsToManagedSpaceOperation": SwapAwayFakeMoveWindows.self,
]

// MARK: - Desk

/// The #2884 swap's desk, shared by its suites. Topology: the #888
/// fixture, Desktop 1 (id 10) shown and Desktop 2 (id 11) hidden on
/// screen 1, which lays out Spaces 1 and 2. Yours is window 2, the
/// middle of 1 2 3 in Space 1; the away window 7 is on Desktop 2,
/// remembered in Space 2 at rank 0.
@MainActor
struct SwapAwayDesk {
    let pid: pid_t = 900_210
    let bundle = "app.test.swap"
    let away = WindowID(7)
    let mine = WindowID(2)

    func makeCore(bridge: Bool = true) -> KiwiCore {
        SwapAwayBridge.moves = []
        SwapAwayBridge.onMove = nil
        NativeSpaces.spacesOverride = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        NativeSpaces.activeSpaceIDOverride = 10
        pinTwoDisplays()
        WMBridge.classResolverOverride =
            bridge ? { swapAwayBridgeClasses[$0] } : { _ in nil }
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
