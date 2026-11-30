import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// What runs when the connected screens form a setup the profile
/// does not know (#3644 ▸ previews ruling 8, per-count default
/// rulings 1 and 2): this Mac's default for the count loads silently
/// with the suggested arrangement and stores nothing; with none, the
/// window asks while the running profile keeps running with it.
@Suite("Unknown-setup selection (#3644)", .serialized)
@MainActor
struct UnknownSetupSelectionTests {
    private let laptop = Display(
        id: DisplayID(1),
        name: "LAPTOP",
        frame: CGRect(x: 2560, y: 0, width: 1440, height: 900)
    )
    private let lg = Display(
        id: DisplayID(2),
        name: "LG",
        frame: CGRect(x: 0, y: 0, width: 2560, height: 1440)
    )

    /// "Desk" holds LG + laptop (LG Screen 1) with its first Space
    /// pinned to the LG and its second to the laptop; only the
    /// laptop is connected now, which Desk has never seen.
    private func deskUnplugged(
        heard: Heard
    ) throws -> (KiwiCore, lgSpace: SpaceID, laptopSpace: SpaceID) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3644-sel-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([lg, laptop]))
        core.execute("save_profile", args: [.string("Desk")])
        var desk = try core.profiles.read(name: "Desk")
        desk.upsert(
            MonitorSet(monitors: [lg.fingerprint, laptop.fingerprint]),
            reordering: true
        )
        let spaces = desk.orderedSpaces
        try #require(spaces.count >= 2)
        desk.replacePins(
            with: ScreenPins([
                spaces[0]: ScreenSlotKey(count: 2, number: 1)!,
                spaces[1]: ScreenSlotKey(count: 2, number: 2)!,
            ])
        )
        try core.profiles.write(desk)
        core.execute("load_profile", args: [.string("Desk")])
        core.onNewScreenSetup = { ask, announcing in
            if announcing, let ask { heard.asks.append(ask) }
        }
        return (core, spaces[0], spaces[1])
    }

    private func unplug(_ core: KiwiCore) {
        core.handle(.displaysChanged([laptop]))
    }

    @Test("with no default the running profile runs with the suggestion")
    func runningProfileRunsTheSuggestion() throws {
        let heard = Heard()
        let (core, lgSpace, laptopSpace) = try deskUnplugged(heard: heard)
        unplug(core)
        #expect(heard.asks.map(\.suggested) == ["Desk"])
        #expect(core.profiles.currentName == "Desk")
        // Both land on the laptop, now Screen 1.
        let expected = ScreenAreaKey(fingerprint: laptop.fingerprint)
            .description
        #expect(core.spacePins[lgSpace] == expected)
        #expect(core.spacePins[laptopSpace] == expected)
        // Nothing is stored: Desk still knows two screens only.
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.screenCounts == [2])
    }

    @Test("a default for the count loads silently and stores nothing")
    func defaultLoadsSilently() throws {
        let heard = Heard()
        let (core, lgSpace, _) = try deskUnplugged(heard: heard)
        try core.setDefaultProfile("Desk", count: 1)
        #expect(core.profiles.defaultProfile(count: 1)?.name == "Desk")
        unplug(core)
        #expect(heard.asks.isEmpty)
        #expect(
            core.spacePins[lgSpace]
                == ScreenAreaKey(fingerprint: laptop.fingerprint)
                .description
        )
        let desk = try core.profiles.read(name: "Desk")
        #expect(!desk.knows(count: 1))
    }

    @Test("Use adds the count with the arrangement, never the default")
    func useAddsTheCount() throws {
        let heard = Heard()
        let (core, lgSpace, laptopSpace) = try deskUnplugged(heard: heard)
        unplug(core)
        let order = core.newScreenSetupOrder(for: "Desk")
        try core.useForNewScreens(
            named: "Desk",
            order: order,
            alwaysUse: false
        )
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.screenCounts == [1, 2])
        let one = ScreenSlotKey(count: 1, number: 1)!
        #expect(desk.spaceMonitorMap.view(count: 1)[lgSpace] == one)
        #expect(desk.spaceMonitorMap.view(count: 1)[laptopSpace] == one)
        // The two-screen arrangement is untouched.
        #expect(
            desk.spaceMonitorMap.view(count: 2)[lgSpace]
                == ScreenSlotKey(count: 2, number: 1)
        )
        #expect(core.profiles.defaultProfile(count: 1) == nil)
    }

    @Test("Use refuses an arrangement naming another count's number")
    func useRefusesAForeignArrangement() throws {
        let heard = Heard()
        let (core, lgSpace, _) = try deskUnplugged(heard: heard)
        unplug(core)
        let order = core.newScreenSetupOrder(for: "Desk")
        #expect(throws: NewScreenSetupRefusal.arrangementInvalid) {
            try core.useForNewScreens(
                named: "Desk",
                order: order,
                arrangement: [lgSpace: ScreenSlotKey(count: 2, number: 1)!],
                alwaysUse: false
            )
        }
        #expect(try !core.profiles.read(name: "Desk").knows(count: 1))
    }

    @Test("Use refuses a Space the profile does not declare")
    func useRefusesAnUndeclaredSpace() throws {
        let heard = Heard()
        let (core, _, _) = try deskUnplugged(heard: heard)
        unplug(core)
        let order = core.newScreenSetupOrder(for: "Desk")
        #expect(throws: NewScreenSetupRefusal.arrangementInvalid) {
            try core.useForNewScreens(
                named: "Desk",
                order: order,
                arrangement: [
                    SpaceID("Ghost"): ScreenSlotKey(count: 1, number: 1)!
                ],
                alwaysUse: false
            )
        }
    }

    /// Another profile holds the laptop alone: the Save takes
    /// nothing from it, and Desk keeps the count dormant with the
    /// arrangement it ran.
    @Test("a Save on screens another profile holds admits the count")
    func saveOnAHeldSetupAdmitsTheCount() throws {
        let heard = Heard()
        let (core, lgSpace, _) = try deskUnplugged(heard: heard)
        unplug(core)
        try core.profiles.write(
            Profile(
                name: "Solo",
                monitorSets: [MonitorSet(monitors: [laptop.fingerprint])],
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        _ = try core.persistProfile(named: "Desk", modes: nil)
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.knows(count: 1))
        #expect(desk.sets(count: 1).isEmpty)
        #expect(
            desk.spaceMonitorMap.view(count: 1)[lgSpace]
                == ScreenSlotKey(count: 1, number: 1)
        )
        let solo = try core.profiles.read(name: "Solo")
        #expect(solo.set(matching: [laptop.fingerprint]) != nil)
    }

    @Test("Later runs the shown arrangement for the session alone")
    func laterRunsForTheSession() throws {
        let heard = Heard()
        let (core, lgSpace, laptopSpace) = try deskUnplugged(heard: heard)
        unplug(core)
        let order = core.newScreenSetupOrder(for: "Desk")
        let one = ScreenSlotKey(count: 1, number: 1)!
        try core.laterForNewScreens(
            named: "Desk",
            order: order,
            arrangement: [laptopSpace: one]
        )
        #expect(core.spacePins[lgSpace] == nil)
        #expect(
            core.newScreenSetupArrangement(for: "Desk", in: order)
                == [laptopSpace: one]
        )
        #expect(try !core.profiles.read(name: "Desk").knows(count: 1))
        // A re-report of the same screens keeps Later's arrangement.
        core.handle(.displaysChanged([laptop]))
        #expect(core.spacePins[lgSpace] == nil)
    }

    @Test("a Save at the unknown count adds the setup and its pins")
    func saveAddsTheCount() throws {
        let heard = Heard()
        let (core, lgSpace, _) = try deskUnplugged(heard: heard)
        unplug(core)
        _ = try core.persistProfile(named: "Desk", modes: nil)
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.knows(count: 1))
        #expect(
            desk.spaceMonitorMap.view(count: 1)[lgSpace]
                == ScreenSlotKey(count: 1, number: 1)
        )
        #expect(desk.spaceMonitorMap.view(count: 2)[lgSpace] != nil)
    }

    @Test("a default outlives its profile's arrangement")
    func defaultOutlivesTheArrangement() throws {
        let heard = Heard()
        let (core, _, _) = try deskUnplugged(heard: heard)
        try core.setDefaultProfile("Desk", count: 3)
        let desk = try core.profiles.read(name: "Desk")
        #expect(!desk.knows(count: 3))
        #expect(core.profiles.defaultProfile(count: 3)?.name == "Desk")
        #expect(
            ProfileManager.defaultCounts(
                of: desk,
                in: core.profiles.defaultIDs
            ) == [3]
        )
    }
}

private final class Heard {
    var asks: [NewScreenSetup] = []
}
