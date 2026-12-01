import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Desktop binding entry names its screen count (#3644 ▸
/// data-model ruling 6, roadmap ruling 2): one stored before counts
/// is pinned at the first load to the counts its profile knows then
/// and never follows a count learned later, the verb files one
/// entry per count its profile knows, and the gate fires a pinned
/// entry only at its own count.
///
/// `.serialized`: the topology overrides are process-global.
@MainActor
@Suite("Desktop binding count pin (#3644)", .serialized)
struct DesktopBindingCountPinTests {
    private let stamp = DesktopIdentity(raw: "STAMP-PIN")

    private func makeCore() -> KiwiCore {
        makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-pin-\(UUID().uuidString)")
        )
    }

    /// Pinned 100x100 displays (#531), `"D<n>:100x100"`.
    private func connect(_ core: KiwiCore, _ count: Int) {
        for id in 1...3 {
            core.state.workspaces.removeDisplay(DisplayID(UInt32(id)))
        }
        for id in 0..<count {
            core.state.workspaces.upsertDisplay(
                Display(
                    id: DisplayID(UInt32(id + 1)),
                    name: "D\(id + 1)",
                    frame: CGRect(
                        x: CGFloat(id) * 100,
                        y: 0,
                        width: 100,
                        height: 100
                    )
                )
            )
        }
    }

    /// A profile holding one setup per count in `counts`.
    private func profile(_ name: String, counts: [Int]) -> Profile {
        Profile(
            name: name,
            monitorSets: counts.map { count in
                MonitorSet(monitors: (1...count).map { "D\($0):100x100" })
            },
            spaceModes: ["1": .bsp],
            settings: TilingSettings()
        )
    }

    private func pinTopology() {
        NativeSpaces.spacesOverride = [
            NativeSpace(
                id: 11,
                displayUUID: "UUID-A",
                isCurrent: true,
                identity: stamp
            )
        ]
        NativeSpaces.mainDisplayUUIDOverride = "UUID-A"
        NativeSpaces.activeSpaceIDOverride = 11
    }

    private func reset() {
        NativeSpaces.spacesOverride = nil
        NativeSpaces.mainDisplayUUIDOverride = nil
        NativeSpaces.activeSpaceIDOverride = nil
    }

    @Test("a stored unpinned entry pins to its profile's counts once")
    func promotionPinsOnce() throws {
        let core = makeCore()
        try core.guiConfigStore.saveIncludingBindings(GuiConfig())
        var desk = try core.profiles.write(profile("Desk", counts: [2]))
        let legacy: [DesktopKey: DesktopBinding] = [
            .number(1): DesktopBinding(profiles: ["Desk"], desktop: 1),
            .number(2): DesktopBinding(profiles: ["Nobody"], desktop: 2),
        ]
        try core.guiConfigStore.saveBindings(legacy)
        core.desktopBindings = legacy
        core.promotePendingBindings()
        let stored = core.guiConfigStore.bindingsFile.load()
        #expect(
            stored.profileBindings[.number(1)]?.entries.map(\.count)
                == [2]
        )
        #expect(
            core.desktopBindings[.number(1)]?.entries.map(\.count)
                == [2]
        )
        // A profile that cannot be read stays unpinned.
        #expect(
            stored.profileBindings[.number(2)]?.entries.map(\.count)
                == [nil]
        )
        // A count the profile learns later is not followed.
        desk.admit(count: 1)
        desk = try core.profiles.write(desk)
        core.promotePendingBindings()
        #expect(
            core.guiConfigStore.bindingsFile.load()
                .profileBindings[.number(1)]?.entries.map(\.count) == [2]
        )
    }

    /// A profile that knows no screen reads count 0; pinning to it
    /// would write a count the decoder refuses, and the whole file
    /// would then read empty. Saved with no screen connected, the
    /// profile reads `[0]`.
    @Test("a profile that knows no screen leaves its entry unpinned")
    func zeroCountStaysUnpinned() throws {
        let core = makeCore()
        try core.guiConfigStore.saveIncludingBindings(GuiConfig())
        core.execute("save_profile", args: [.string("Bare")])
        try #require(
            try core.profiles.read(name: "Bare").screenCounts == [0]
        )
        #expect(core.bindingCounts(of: .init(name: "Bare")) == nil)
        let legacy: [DesktopKey: DesktopBinding] = [
            .number(1): DesktopBinding(profiles: ["Bare"], desktop: 1)
        ]
        try core.guiConfigStore.saveBindings(legacy)
        core.desktopBindings = legacy
        core.promotePendingBindings()
        let stored = core.guiConfigStore.bindingsFile.load()
        #expect(stored.profileBindings[.number(1)]?.names == ["Bare"])
        #expect(
            stored.profileBindings[.number(1)]?.entries.map(\.count)
                == [nil]
        )
        // The record's own pin refuses count 0 as well.
        var record = DesktopBinding(profiles: ["Bare"], desktop: 1)
        record.promote({ _ in nil }, counts: { _ in [0] })
        #expect(record.entries.map(\.count) == [nil])
    }

    @Test("the stored file names each entry's count")
    func storedFileCarriesTheCount() throws {
        let core = makeCore()
        let bound = DesktopBinding(
            entries: [.init(name: "Desk", count: 2)],
            desktop: 1
        )
        try core.guiConfigStore.saveBindings([.number(1): bound])
        let read = core.guiConfigStore.bindingsFile.load()
        // Format 2 is the bump an older build refuses (#3644).
        #expect(read.format == 2)
        #expect(DesktopBindingsFile.currentFormat == 2)
        #expect(read.profileBindings[.number(1)] == bound)
    }

    @Test("the verb files one entry per count the profile knows")
    func verbFilesEveryKnownCount() throws {
        defer { reset() }
        pinTopology()
        let core = makeCore()
        connect(core, 1)
        try core.profiles.save(profile("Desk", counts: [1, 2]))
        core.execute(
            "bind_profile_to_desktop",
            args: [.number(1), .string("Desk")]
        )
        #expect(
            core.desktopBindings[.identity(stamp)]?.entries.map(\.count)
                == [1, 2]
        )
    }

    @Test("an entry fires only at its own count")
    func gateHoldsTheCount() throws {
        defer { reset() }
        pinTopology()
        let core = makeCore()
        connect(core, 1)
        let desk = try core.profiles.write(profile("Desk", counts: [1, 2]))
        let binding = DesktopBinding(
            entries: [.init(id: desk.id, name: "Desk", count: 2)],
            desktop: 1
        )
        guard
            case .failure(.screenCount(let saved, 1)) =
                core.boundProfile(of: binding)
        else {
            Issue.record("a count-2 entry fired at one screen")
            return
        }
        #expect(saved.map(\.counts) == [[2]])
        connect(core, 2)
        guard case .success(let pick) = core.boundProfile(of: binding)
        else {
            Issue.record("a count-2 entry stood aside at two screens")
            return
        }
        #expect(pick.profile.name == "Desk")
    }

    @Test("an unpinned entry answers for its profile's counts")
    func unpinnedFollowsUntilPinned() throws {
        defer { reset() }
        pinTopology()
        let core = makeCore()
        connect(core, 1)
        _ = try core.profiles.write(profile("Desk", counts: [1]))
        let binding = DesktopBinding(profiles: ["Desk"], desktop: 1)
        guard case .success(let pick) = core.boundProfile(of: binding)
        else {
            Issue.record("an unpinned entry stood aside at its count")
            return
        }
        #expect(pick.profile.name == "Desk")
    }

    /// A pin made by the promotion stands down for an entry already
    /// pinned for that count and scope, even one filed AFTER it in
    /// binding order, so the later bind keeps winning.
    @Test("a new pin yields to a pinned twin, wherever it sits")
    func pinYieldsToALaterTwin() {
        var record = DesktopBinding(
            entries: [
                .init(name: "Draft"),
                .init(name: "Desk", count: 2),
            ],
            desktop: 1
        )
        let changed = record.promote(
            { _ in nil },
            counts: { $0.name == "Draft" ? [2] : nil }
        )
        #expect(changed)
        #expect(record.entries == [.init(name: "Desk", count: 2)])
    }

    /// Bound only for other counts: the refusal names each profile
    /// by the file its id resolves to, never a stale label, with
    /// every count it is bound for merged into one row.
    @Test("an other-count refusal names the profile once, by its file")
    func otherCountCensusMerges() throws {
        defer { reset() }
        pinTopology()
        let core = makeCore()
        connect(core, 1)
        let desk = try core.profiles.write(
            profile("Desk", counts: [2, 3])
        )
        let binding = DesktopBinding(
            entries: [
                .init(id: desk.id, name: "Old label", count: 2),
                .init(id: desk.id, name: "Old label", count: 3),
            ],
            desktop: 1
        )
        guard
            case .failure(.screenCount(let saved, 1)) =
                core.boundProfile(of: binding)
        else {
            Issue.record("other-count entries did not stand aside")
            return
        }
        #expect(saved.map(\.name) == ["Desk"])
        #expect(saved.map(\.counts) == [[2, 3]])
    }
}
