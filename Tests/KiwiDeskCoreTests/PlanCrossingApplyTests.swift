import Foundation
import Testing

@testable import KiwiDeskCore

/// The #3805 crossing through a real apply: a profile owing the
/// plan at two screens is loaded on `HeldSpaceDesk`'s built-in and
/// DELL, and the crossed pins land live and in the file. The frozen
/// plan puts 1–4 on the main screen (the built-in, leftmost) and
/// 5–8 on the DELL; Space 6 is on the Main list and Space 8 is
/// pinned to the built-in, so neither is pinned to the DELL.
@Suite("The plan crossing writes through an apply (#3805)", .serialized)
@MainActor
struct PlanCrossingApplyTests {
    private let desk = HeldSpaceDesk()
    private let spaces = (1...8).map { SpaceID($0) }
    private var screens: [String] {
        [desk.builtIn.fingerprint, desk.dell.fingerprint]
    }
    private func key(_ number: Int) -> ScreenSlotKey {
        ScreenSlotKey(count: 2, number: number)!
    }

    /// A core on both screens with "plan" written through the
    /// encoder, owing `owed`, and loaded. Main is the built-in,
    /// pinned after `makeTestCore`, which sets its own; the caller
    /// saves and restores the override.
    private func loaded(owed: Set<Int> = [2]) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3805-\(UUID().uuidString)")
        )
        let builtIn = desk.builtIn.id
        PositionalDisplays.mainIDOverride = { builtIn }
        var modes: [SpaceID: LayoutMode] = [:]
        for space in spaces { modes[space] = .bsp }
        try core.profiles.write(
            Profile(
                name: "plan",
                monitorSets: [MonitorSet(monitors: screens)],
                spaceMonitorMap: ScreenOrder(screens).storing(
                    runtime: [SpaceID(8): desk.builtIn.fingerprint],
                    over: ScreenPins()
                ),
                planOwed: owed,
                planMainSpaces: [SpaceID(6)],
                spaces: spaces,
                spaceModes: modes,
                settings: TilingSettings()
            )
        )
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        core.execute("load_profile", args: [.string("plan")])
        #expect(core.profiles.currentName == "plan")
        return core
    }

    private func stored(_ core: KiwiCore) throws -> Profile {
        try core.profiles.read(name: "plan")
    }

    @Test("the apply pins the plan live and in the file")
    func applyWritesTheCrossing() throws {
        let saved = PositionalDisplays.mainIDOverride
        defer { PositionalDisplays.mainIDOverride = saved }
        let core = try loaded()
        let dell = desk.dell.fingerprint
        #expect(core.spacePins[SpaceID(5)] == dell)
        #expect(core.spacePins[SpaceID(7)] == dell)
        #expect(core.spacePins[SpaceID(6)] == nil)
        #expect(core.spacePins[SpaceID(8)] == desk.builtIn.fingerprint)
        #expect(core.spacePins[SpaceID(1)] == nil)
        let file = try stored(core)
        #expect(file.planOwed == nil)
        #expect(file.planMainSpaces == nil)
        let view = ScreenOrder(screens).view(of: file.spaceMonitorMap)
        #expect(
            view == [
                SpaceID(5): key(2), SpaceID(7): key(2),
                SpaceID(8): key(1),
            ]
        )
    }

    @Test("only the connected count's debt ends; the Main list stays")
    func otherCountStaysOwed() throws {
        let saved = PositionalDisplays.mainIDOverride
        defer { PositionalDisplays.mainIDOverride = saved }
        let core = try loaded(owed: [2, 3])
        let file = try stored(core)
        #expect(file.planOwed == [3])
        #expect(file.planMainSpaces == [SpaceID(6)])
    }

    @Test("a second apply writes nothing")
    func secondApplyIsANoOp() throws {
        let saved = PositionalDisplays.mainIDOverride
        defer { PositionalDisplays.mainIDOverride = saved }
        let core = try loaded()
        let url = try core.profiles.fileURL(name: "plan")
        let before = try Data(contentsOf: url)
        core.execute("load_profile", args: [.string("plan")])
        #expect(try Data(contentsOf: url) == before)
        #expect(core.spacePins[SpaceID(5)] == desk.dell.fingerprint)
    }

    /// A synced change in flight stands the write down; the read
    /// still crosses, so nothing moves.
    @Test("a sync adoption stands the write down")
    func syncAdoptionStandsDown() throws {
        let saved = PositionalDisplays.mainIDOverride
        defer { PositionalDisplays.mainIDOverride = saved }
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3805-\(UUID().uuidString)")
        )
        let builtIn = desk.builtIn.id
        PositionalDisplays.mainIDOverride = { builtIn }
        core.sync.adopting += 1
        defer { core.sync.adopting -= 1 }
        var modes: [SpaceID: LayoutMode] = [:]
        for space in spaces { modes[space] = .bsp }
        try core.profiles.write(
            Profile(
                name: "plan",
                monitorSets: [MonitorSet(monitors: screens)],
                planOwed: [2],
                spaces: spaces,
                spaceModes: modes,
                settings: TilingSettings()
            )
        )
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        core.execute("load_profile", args: [.string("plan")])
        #expect(try stored(core).planOwed == [2])
        #expect(core.spacePins[SpaceID(5)] == desk.dell.fingerprint)
    }
}
