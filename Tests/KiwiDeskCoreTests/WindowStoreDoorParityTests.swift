import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Every window-keyed store of `StateCoordinator`, `TilingEngine`
/// and `KiwiCore` answers each door a window's id leaves by
/// (#4001): the re-key, a close, its app's exit after a hide, an
/// away window's prune and the #634 reset. `CGWindowID`s are
/// reused, so a store a door misses speaks for a stranger later.
///
/// The roster is REFLECTED (`parity-tests.md`): a stored property
/// whose type names `WindowID` reds here until it joins
/// `register`. Every store is seeded with one window, each door is
/// driven through its real event, and the stores still naming the
/// window must be exactly the ones `left` gives a reason for, so a
/// missed call and a stale reason red alike.
///
/// Limitation, per the parity rule: the roster reads the TYPE
/// NAME, so a store wrapped in a type of its own (`pocket`,
/// `placements`, `jump`, `profilePartitioning`, `crossSession`,
/// `visionFill`) is invisible and its doors are not checked here:
/// it owes a door test of its own. `DesktopMemory`'s stores are
/// `DesktopMemoryStoreParityTests`'. Closures (the machine seams)
/// are skipped.
@Suite("Window store door parity (#4001)", .serialized)
@MainActor
struct WindowStoreDoorParityTests {
    private let pid: pid_t = 909_930
    private let old = WindowID(90_031)
    private let new = WindowID(90_032)

    /// The `WindowID`-naming stored properties, by owner and label.
    private func roster(_ core: KiwiCore) -> [String: Any] {
        storeRoster(
            owners: [
                "state": core.state, "tiler": core.tiler, "core": core,
            ],
            naming: "WindowID"
        )
    }

    private func left(_ core: KiwiCore, by id: WindowID) -> Set<String> {
        Set(roster(core).filter { storeNames($0.value, id) }.keys)
    }

    private func makeCore() -> KiwiCore {
        let core = makeAuthorityCore()
        core.desktopMemory.topology.pinnedSpaces = [
            authoritySpace(1, display: "UUID-A", current: true),
            authoritySpace(4, display: "UUID-A"),
        ]
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.state.workspaces.ensureSpace(SpaceID(1))
        core.state.workspaces.activate(SpaceID(1))
        for (id, owner) in [(WindowID(1), pid_t(7)), (old, pid)] {
            core.handle(
                .windowCreated(
                    ManagedWindow(id: id, pid: owner, appName: "App\(owner)")
                )
            )
        }
        return core
    }

    /// A core whose every registered store names `old`, live.
    private func seeded() -> KiwiCore {
        let core = makeCore()
        let now = Date()
        core.state.seedWindowStores(old, pid: pid)
        core.state.returningFocus = old
        core.selfRaiseStamps[old] = now
        core.zOrderRaiseEchoes[old] = now
        core.lastLeftClick = (at: now, point: .zero, reached: old)
        core.pendingFocusRaise = old
        core.pendingMouseWarp = old
        core.stickyReachInFlightAt[old] = now
        core.desktopMoveDepartures[old] = now
        core.recentReturns[old] = now
        core.ownFronts[old] = now
        core.refiledWindows.insert(old)
        core.tiler.dragExemptWindow = old
        core.tiler.maximizeEndedByDrag = old
        core.tiler.issuedCorroborationProbes = [(old, .zero)]
        core.tiler.monocleShownMembers[SpaceID(1)] = old
        core.tiler.cellPlates[SpaceID(1)] = [old: .zero]
        core.tiler.stashedFrames[old] = .zero
        core.tiler.stashSent[old] = .init(frame: .zero)
        core.tiler.stateChangeWindows = [old]
        core.tiler.userResizedWindows = [old]
        return core
    }

    private func expect(
        _ core: KiwiCore,
        _ door: Door,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let still = left(core, by: old)
        let reasons = Set(Self.left[door, default: [:]].keys)
        #expect(
            still.subtracting(reasons).sorted() == [],
            "\(door) leaves these naming the window",
            sourceLocation: sourceLocation
        )
        #expect(
            reasons.subtracting(still).sorted() == [],
            "\(door) ends these, so their reason is stale",
            sourceLocation: sourceLocation
        )
    }

    @Test("every window-keyed store is in the register")
    func registerIsTheReflectedRoster() {
        defer { resetAuthorityOverrides() }
        let found = Set(roster(makeCore()).keys)
        #expect(found.subtracting(Self.register).sorted() == [])
        #expect(Self.register.subtracting(found).sorted() == [])
        for (door, stores) in Self.left {
            #expect(
                Set(stores.keys).isSubset(of: Self.register),
                "\(door) excuses an unregistered store"
            )
        }
    }

    @Test("the fixture seeds every registered store")
    func fixtureSeedsEveryStore() {
        defer { resetAuthorityOverrides() }
        let found = left(seeded(), by: old)
        #expect(Self.register.subtracting(found).sorted() == [])
    }

    @Test("a native-tab re-key moves every store to the new id")
    func rekey() {
        defer { resetAuthorityOverrides() }
        let core = seeded()
        // The carry is read ahead of the pass, which spends a
        // shown window's stash and maximize records.
        core.defersEventRetiles = true
        let before = roster(core)
        core.handle(.windowRekeyed(old, new))
        let after = roster(core)
        let carried = left(core, by: new)
        let owed = Self.register
            .subtracting(Self.left[.rekeyCarries, default: [:]].keys)
        #expect(owed.subtracting(carried).sorted() == [])
        #expect(
            carried.subtracting(owed).sorted() == [],
            "the re-key carries these, so their reason is stale"
        )
        for name in owed.sorted() {
            // A value may name its own window (`AwayWindow.id`).
            let was = before[name].flatMap { storeEntry($0, old) }?
                .replacingOccurrences(of: "\(old.raw)", with: "\(new.raw)")
            #expect(
                after[name].flatMap { storeEntry($0, new) } == was,
                "the re-key changes \(name)'s entry"
            )
        }
        core.defersEventRetiles = false
        core.retile()
        expect(core, .rekeyDrops)
    }

    @Test("a close reaches every store")
    func close() {
        defer { resetAuthorityOverrides() }
        let core = seeded()
        // What the create fold already ended for a live window.
        core.state.awayWindows = [:]
        core.state.restoredFrames = [:]
        core.state.unjudgedFilings = []
        core.handle(.windowDestroyed(old, wasMinimized: false))
        expect(core, .close)
    }

    @Test("a hidden app's exit reaches every store")
    func exitAfterHide() {
        defer { resetAuthorityOverrides() }
        let core = seeded()
        core.handle(.windowHidden(old))
        core.quitApp(pid)
        expect(core, .exitAfterHide)
    }

    @Test("an away window's prune reaches every store")
    func prune() {
        defer { resetAuthorityOverrides() }
        let core = seeded()
        core.desktopMemory.readWindowSpace = { _ in .hosted(4) }
        core.handle(.windowDestroyed(old, wasMinimized: false))
        #expect(core.state.awayWindows[old] != nil)
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.fold(DesktopCensus(hosts: [:], shown: [1]), pruning: true)
        expect(core, .prune)
    }

    @Test("the arrangement reset reaches every remembered store")
    func reset() {
        defer { resetAuthorityOverrides() }
        let core = seeded()
        core.discardSavedArrangement()
        expect(core, .reset)
    }
}
