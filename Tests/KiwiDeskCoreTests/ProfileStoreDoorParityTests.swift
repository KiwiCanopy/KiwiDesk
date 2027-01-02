import Foundation
import Testing

@testable import KiwiDeskCore

/// The profile axis of `SpaceStoreDoorParityTests` (#4612): every
/// store that holds a profile's NAME follows its rename
/// (`renameProfile`) and ends with its deletion (`deleteProfile`), or
/// says in `left` why not. A store is found by the type it is declared
/// with, so one that wraps a name in a new type, or keys a bare
/// `String`, joins `carriers` or `register` by hand, and a new owner
/// joins `roster(_:)`. Outside it: `layoutHistory`, whose steps keep the
/// old name, so the next undo clears them; and `crash`, whose last
/// autosave does until the next one.
@Suite("Profile store door parity (#4612)", .serialized)
@MainActor
struct ProfileStoreDoorParityTests {
    private enum Door: Hashable { case rename, delete }

    private static let register: Set<String> = [
        "state.heldSpaces", "state.profilePartitioning",
        "state.crossSession", "state.pocket",
        "memory.sessionRatios", "memory.owedSizeChecks",
        "memory.sizesLeft",
        "core.appWideLedger", "core.installedKeybindings",
        "core.desktopBindings",
        "profiles.active", "profiles.savedModesRecord",
        "profiles.screenOrders", "sleepWake.snapshot",
    ]

    /// Found by type, but set only while an apply runs.
    private static let inFlight: Set<String> = ["memory.installing"]

    /// The types that carry a profile's name.
    private static let carriers = [
        "Arrangement", "HeldOrigin", "SizeCheck", "PocketSlot",
        "ProfilePartitioning", "CrossSessionMatch", "AppWideLedger",
        "InstalledKeybindings", "DesktopBinding", "ActiveProfile",
        "ScreenOrderSession", "profile: String", "StateSnapshot",
    ]

    /// Door → store → why it may still name the old profile after it.
    private static let left: [Door: [String: String]] = [
        .rename: [
            "sleepWake.snapshot":
                "its arrangement moves, the one name a wake reads; its "
                + "holds and records are a boot's"
        ],
        .delete: [
            "state.heldSpaces":
                "nothing is live after this fixture's deletion, so the "
                + "hold ends at the next load "
                + "(`HeldSpaceProfileGoneTests`)",
            "state.crossSession":
                "closes at its next pass, which finds another "
                + "arrangement live (`crossSessionStillApplies`)",
            "core.desktopBindings":
                "a binding stays and says its profile is missing",
            "core.installedKeybindings":
                "what is installed, until the next install",
            "sleepWake.snapshot":
                "a wake replays nothing under another arrangement "
                + "(#4613)",
            "profiles.savedModesRecord":
                "tagged with its profile, so it answers for no other",
        ],
    ]

    private let old = "Work"
    private let new = "Office"

    private func roster(_ core: KiwiCore) -> [String: Any] {
        Self.carriers.reduce(into: [:]) { found, name in
            found.merge(
                storeRoster(
                    owners: [
                        "state": core.state, "core": core,
                        "memory": core.desktopMemory,
                        "profiles": core.profiles,
                        "sleepWake": core.sleepWake,
                    ],
                    naming: name
                )
            ) { $1 }
        }
    }

    private func naming(_ name: String, in core: KiwiCore) -> Set<String> {
        Set(roster(core).filter { storeNames($0.value, name) }.keys)
    }

    /// A core with `old` live and named by every registered store.
    private func seeded() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-4612-\(UUID().uuidString)")
        )
        try core.profiles.save(KeepFixture.profile(old))
        let owner = HeldOrigin.Arrangement.profile(old)
        try #require(core.liveArrangement == owner)
        let held = SpaceID("T1")
        core.state.workspaces.ensureSpace(held)
        core.state.windows.upsert(
            ManagedWindow(id: WindowID(1), pid: 7, appName: "App")
        )
        core.state.workspaces.add(WindowID(1), to: held)
        core.state.heldSpaces[held] = HeldOrigin(
            name: held,
            screen: "gone",
            icon: nil,
            arrangement: owner
        )
        core.state.profilePartitioning.record([], as: owner)
        core.state.crossSession = CrossSessionMatch(
            core.sessionSnapshot(),
            arrangement: owner
        ) { _ in true }
        let other = SpaceID("2")
        var slot = PocketSlot(window: WindowID(2), phase: .pocketed)
        slot.place = .init(space: other, arrangement: owner, rank: 0)
        core.state.pocket = [slot]
        var sizes = SessionRatios()
        sizes.masterRatio = 0.7
        let memory = core.desktopMemory
        memory.sessionRatios[4] = [owner: [other: sizes]]
        let check = SizeCheck(owner: owner, space: other, desktop: 4)
        memory.owedSizeChecks = [check]
        memory.sizesLeft = [WindowID(3): check]
        core.appWideLedger.owed = [old: AppWideSettings()]
        core.installedKeybindings = .structured(
            [],
            profile: .init(name: old, layers: nil),
            skipped: []
        )
        core.desktopBindings[.number(2)] = DesktopBinding(
            profiles: [old],
            desktop: 2
        )
        core.profiles.sessionArrangement = SessionArrangement(
            profile: old,
            screens: [],
            pins: [:]
        )
        core.sleepWake.captureState = { [weak core] in
            core?.sessionSnapshot()
        }
        core.sleepWake.systemWillRest(.direct)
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
            "\(door) leaves the old name in these",
            sourceLocation: sourceLocation
        )
        #expect(
            reasons.subtracting(still).sorted() == [],
            "\(door) reaches these, so their reason is stale",
            sourceLocation: sourceLocation
        )
    }

    @Test("every store of a profile's name is in the register")
    func registerIsTheReflectedRoster() throws {
        let found = Set(roster(makeTestCore()).keys)
            .subtracting(Self.inFlight)
        #expect(found.subtracting(Self.register).sorted() == [])
        #expect(Self.register.subtracting(found).sorted() == [])
    }

    @Test("the fixture seeds every registered store")
    func fixtureSeedsEveryStore() throws {
        let found = naming(old, in: try seeded())
        #expect(Self.register.subtracting(found).sorted() == [])
    }

    @Test("a rename moves every store to the new name")
    func rename() throws {
        let core = try seeded()
        try core.renameProfile(from: old, to: new)
        expect(naming(old, in: core), .rename)
        let carried = naming(new, in: core)
        #expect(Self.register.subtracting(carried).sorted() == [])
    }

    @Test("a deletion ends every store")
    func delete() throws {
        let core = try seeded()
        try core.deleteProfile(named: old)
        expect(naming(old, in: core), .delete)
    }
}
