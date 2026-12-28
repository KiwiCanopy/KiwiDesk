import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The Space axis of `WindowStoreDoorParityTests` (#4001): every
/// Space-keyed store of `StateCoordinator`, `TilingEngine`,
/// `KiwiCore` and `DesktopMemory` follows a held Space's renumber
/// (`moveMembers`), goes home with it (`refileHeldSpaces`), follows a
/// live Space's rename (`renameLiveSpaces`, #4362) and ends
/// with its Space (`forwardWindows(of:to:)`), or says why not in
/// `left` and `stays`. The roster's limitation is that suite's: a
/// store wrapped in a type of its own (`spaceHistory`,
/// `layoutHistory`, `tiler.settings`) is invisible, `profiles`
/// (Later's session pins, `RenameSpaceCommandTests`) included, and
/// its doors are not checked here.
@Suite("Space store door parity (#4001)", .serialized)
@MainActor
struct SpaceStoreDoorParityTests {
    private let old = SpaceID(3)
    private let home = SpaceID(8)
    private let shown = WindowID(1)
    private let dell = Display(
        id: DisplayID(3),
        name: "DELL",
        frame: CGRect(x: 100, y: 0, width: 200, height: 100)
    )

    private func roster(_ core: KiwiCore) -> [String: Any] {
        // `SizeCheck` and `PocketSlot` name their Space inside, where
        // the type of the store does not show it.
        let names = ["SpaceID", "SizeCheck", "PocketSlot"]
        return names.reduce(into: [:]) { found, name in
            found.merge(
                storeRoster(
                    owners: [
                        "state": core.state, "tiler": core.tiler,
                        "core": core, "memory": core.desktopMemory,
                    ],
                    naming: name
                )
            ) { $1 }
        }
    }

    private func left(_ core: KiwiCore, by id: SpaceID) -> Set<String> {
        Set(roster(core).filter { storeNames($0.value, id) }.keys)
    }

    /// A core whose every registered store names Space 3, which is
    /// held with one window in it.
    private func seeded() -> KiwiCore {
        let core = makeTestCore()
        core.state.workspaces.ensureSpace(SpaceID(1))
        core.state.workspaces.ensureSpace(old)
        core.state.workspaces.activate(SpaceID(1))
        core.state.windows.upsert(
            ManagedWindow(id: shown, pid: 7, appName: "App")
        )
        core.state.workspaces.add(shown, to: old)
        core.state.appRules["app.test"] = old
        core.state.spawnOverride[old] = .first
        core.state.trackCapacities[old] = 2
        core.state.heldSpaces[old] = HeldOrigin(
            name: home,
            screen: dell.fingerprint,
            icon: nil,
            arrangement: .profile("Other")
        )
        core.state.temporaryArmed.insert(old)
        core.state.tilingToggles[old] = false
        core.state.owedShortcutDrops.insert(old)
        core.state.placeholderSpace = old
        core.drawnSpaceModes[old] = .monocle
        core.spacePins[old] = dell.fingerprint
        core.healedSpaces[dell.fingerprint] = old
        core.fallbackSpace = old
        core.initDeclaredSpaces.insert(old)
        core.tiler.monocleShownMembers[old] = shown
        core.tiler.runCovers[old] = RunCover(space: old, runs: [])
        core.tiler.cellPlates[old] = [shown: .zero]
        var sizes = SessionRatios()
        sizes.masterRatio = 0.7
        let memory = core.desktopMemory
        memory.virtualSpaces[.number(2)] = old
        memory.areaSpaces[.number(2)] = ["1": old]
        memory.honoredFocus[old] = [4: shown]
        memory.stackFlips[4] = [old: .right]
        memory.tilingToggles[4] = [old: false]
        memory.tilingToggleDesktop[old] = 4
        memory.sessionRatios[4] = [.profile("Other"): [old: sizes]]
        let check = SizeCheck(
            owner: .profile("Other"),
            space: old,
            desktop: 4
        )
        memory.owedSizeChecks = [check]
        memory.sizesLeft = [shown: check]
        var slot = PocketSlot(window: WindowID(2), phase: .pocketed)
        slot.place = .init(
            space: old,
            arrangement: .profile("Other"),
            rank: 0
        )
        core.state.pocket = [slot]
        return core
    }

    private func expect(
        _ still: Set<String>,
        _ door: Door,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let reasons = Set(Self.left[door, default: [:]].keys)
        #expect(
            still.subtracting(reasons).sorted() == [],
            "\(door) leaves these on the old Space",
            sourceLocation: sourceLocation
        )
        #expect(
            reasons.subtracting(still).sorted() == [],
            "\(door) reaches these, so their reason is stale",
            sourceLocation: sourceLocation
        )
    }

    @Test("every Space-keyed store is in the register")
    func registerIsTheReflectedRoster() {
        let found = Set(roster(makeTestCore()).keys)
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
        let found = left(seeded(), by: old)
        #expect(Self.register.subtracting(found).sorted() == [])
    }

    /// Every store owed `door` hands `new` what `old` had.
    private func expectCarried(
        _ before: [String: Any],
        _ core: KiwiCore,
        to new: SpaceID,
        except reasons: Set<String>
    ) {
        let after = roster(core)
        let carried = left(core, by: new)
        for name in Self.register.subtracting(reasons).sorted() {
            #expect(carried.contains(name), "\(name) is not carried")
            #expect(
                after[name].flatMap { storeEntry($0, new) }
                    == before[name].flatMap { storeEntry($0, old) },
                "the move changes \(name)'s entry"
            )
        }
    }

    @Test("a held renumber moves every store to the new id")
    func renumber() throws {
        let core = seeded()
        let before = roster(core)
        core.reclaimHeldNames(declared: [old], into: .profile("Here"))
        let new = try #require(core.state.heldSpaces.first?.key)
        try #require(new != old)
        expect(left(core, by: old), .renumber)
        expectCarried(
            before,
            core,
            to: new,
            except: Set(Self.left[.renumber, default: [:]].keys)
        )
    }

    @Test("a held Space going home takes every store along")
    func goHome() throws {
        let core = seeded()
        core.state.workspaces.ensureSpace(home)
        core.state.workspaces.upsertDisplay(dell)
        let before = roster(core)
        // The returning hold and focus win over the number's own,
        // as the returning sizes do (#4001 ruling).
        core.tiler.monocleShownMembers[home] = WindowID(99)
        core.desktopMemory.honoredFocus[home] = [4: WindowID(99)]
        let inPlace = core.refileHeldSpaces(
            declared: [home],
            into: .profile("Other")
        )
        try #require(inPlace.isEmpty && core.state.heldSpaces.isEmpty)
        expect(left(core, by: old), .goHome)
        expectCarried(
            before,
            core,
            to: home,
            except: Set(Self.left[.goHome, default: [:]].keys)
                .union(Self.stays.keys)
        )
        let carried = left(core, by: home)
        #expect(
            Set(Self.stays.keys).intersection(carried).sorted() == [],
            "the go-home carries these, so their reason is stale"
        )
    }

    @Test("a rename moves every store to the new name")
    func rename() throws {
        let core = seeded()
        // A held Space is renumbered, never renamed.
        core.state.heldSpaces = [:]
        // Live, so the sizes seeded under it are this Space's.
        try core.profiles.save(KeepFixture.profile("Other"))
        try #require(core.liveArrangement == .profile("Other"))
        let before = roster(core)
        core.renameLiveSpaces([old: home])
        expect(left(core, by: old), .rename)
        expectCarried(
            before,
            core,
            to: home,
            except: Set(Self.left[.rename, default: [:]].keys)
                .union(["state.heldSpaces"])
        )
    }

    @Test("the one Space drop ends every store")
    func drop() {
        let core = seeded()
        core.forwardWindows(of: old, to: SpaceID(1))
        expect(left(core, by: old), .drop)
    }
}
