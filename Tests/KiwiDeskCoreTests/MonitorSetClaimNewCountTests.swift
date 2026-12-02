import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The Profiles page's pick of a setup of a screen count the profile
/// does not know (#3768): the profile gains the count with the
/// arrangement the New Screen Setup window would suggest, and the
/// setup's holder loses it as from any pick.
@Suite("A pick adds a new screen count (#3768)", .serialized)
@MainActor
struct MonitorSetClaimNewCountTests {
    private let dell = Display(
        id: DisplayID(3),
        name: "DELL",
        frame: CGRect(x: -1920, y: 0, width: 1920, height: 1080)
    )
    private let lg = Display(
        id: DisplayID(2),
        name: "LG",
        frame: CGRect(x: 0, y: 0, width: 2560, height: 1440)
    )
    private let laptop = Display(
        id: DisplayID(1),
        name: "LAPTOP",
        frame: CGRect(x: 2560, y: 0, width: 1440, height: 900)
    )
    private let wide = Display(
        id: DisplayID(4),
        name: "WIDE",
        frame: CGRect(x: 4000, y: 0, width: 3440, height: 1440)
    )

    private func makeCore() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3768-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        return core
    }

    /// Saves `name` on `displays` with its set stored in `order`
    /// and, where given, its first two Spaces pinned to `pins`.
    @discardableResult
    private func save(
        _ core: KiwiCore,
        _ name: String,
        on displays: [Display],
        order: [Display],
        pins: [ScreenSlotKey] = []
    ) throws -> [SpaceID] {
        core.handle(.displaysChanged(displays))
        core.execute("save_profile", args: [.string(name)])
        var profile = try core.profiles.read(name: name)
        profile.upsert(
            MonitorSet(monitors: order.map(\.fingerprint)),
            reordering: true
        )
        let spaces = profile.orderedSpaces
        try #require(spaces.count >= pins.count)
        if !pins.isEmpty {
            profile.replacePins(
                with: ScreenPins(
                    Dictionary(
                        uniqueKeysWithValues: zip(spaces, pins).map { $0 }
                    )
                )
            )
        }
        try core.profiles.write(profile)
        return spaces
    }

    private func slot(_ count: Int, _ number: Int) -> ScreenSlotKey {
        ScreenSlotKey(count: count, number: number)!
    }

    /// Lab holds Dell + LG + laptop stored laptop first, neither
    /// sorted nor left to right; Desk holds LG + wide with a Space
    /// on each. The menu hands the set sorted, Dell first. The
    /// suggestion reads Lab's order: the LG is Screen 3 there, and
    /// the wide screen's Space, its screen missing, lands on Lab's
    /// Screen 1, the laptop.
    @Test("a stored set seeds the suggestion in its holder's order")
    func storedSetSeedsTheSuggestion() throws {
        let core = try makeCore()
        let labOrder = [laptop, dell, lg]
        try save(core, "Lab", on: [dell, lg, laptop], order: labOrder)
        let lab = try core.profiles.read(name: "Lab")
        let spaces = try save(
            core,
            "Desk",
            on: [lg, wide],
            order: [lg, wide],
            pins: [slot(2, 1), slot(2, 2)]
        )
        let three = MonitorSet(
            monitors: [dell, lg, laptop].map(\.fingerprint)
        ).sortedKey
        #expect(!core.isConnectedMonitorSet(three))
        let released = try core.claimMonitorSet(three, for: "Desk")
        #expect(released == ["Lab"])
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.screenCounts == [2, 3])
        #expect(
            desk.set(matching: three)?.monitors
                == labOrder.map(\.fingerprint)
        )
        let pins = desk.spaceMonitorMap.view(count: 3)
        #expect(pins[spaces[0]] == slot(3, 3))
        #expect(pins[spaces[1]] == slot(3, 1))
        // The two-screen arrangement is untouched.
        #expect(desk.spaceMonitorMap.view(count: 2)[spaces[0]] == slot(2, 1))
        // Lab keeps the count, dormant, with its own pins.
        let after = try core.profiles.read(name: "Lab")
        #expect(after.isDormant)
        #expect(after.knows(count: 3))
        #expect(after.spaceMonitorMap == lab.spaceMonitorMap)
    }

    /// Home stores LG + laptop with the LG first; Desk knows the
    /// laptop alone, so it shows the pair laptop first, and Later
    /// runs Desk's first Space on the LG, its second on the laptop.
    /// The pick keeps Later's arrangement, by screen, in Home's
    /// order, Later ends with the session's order, and the live pins
    /// follow.
    @Test("the connected set, held in another order, keeps Later's")
    func heldConnectedSetKeepsLater() throws {
        let core = try makeCore()
        try save(core, "Home", on: [lg, laptop], order: [lg, laptop])
        let spaces = try save(
            core,
            "Desk",
            on: [laptop],
            order: [laptop],
            pins: [slot(1, 1), slot(1, 1)]
        )
        core.handle(.displaysChanged([lg, laptop]))
        core.execute("load_profile", args: [.string("Desk")])
        #expect(core.profiles.currentName == "Desk")
        let shown = core.newScreenSetupOrder(for: "Desk")
        #expect(shown.fingerprints == [laptop, lg].map(\.fingerprint))
        try core.laterForNewScreens(
            named: "Desk",
            order: shown,
            arrangement: [spaces[0]: slot(2, 2), spaces[1]: slot(2, 1)]
        )
        let two = MonitorSet(
            monitors: [lg, laptop].map(\.fingerprint)
        ).sortedKey
        let released = try core.claimMonitorSet(two, for: "Desk")
        #expect(released == ["Home"])
        let desk = try core.profiles.read(name: "Desk")
        #expect(
            desk.set(matching: two)?.monitors
                == [lg, laptop].map(\.fingerprint)
        )
        let pins = desk.spaceMonitorMap.view(count: 2)
        #expect(pins[spaces[0]] == slot(2, 1))
        #expect(pins[spaces[1]] == slot(2, 2))
        #expect(core.profiles.sessionArrangement == nil)
        #expect(!core.profiles.isDirty)
        let onLG = ScreenAreaKey(fingerprint: lg.fingerprint).description
        let onLaptop = ScreenAreaKey(fingerprint: laptop.fingerprint)
            .description
        #expect(core.spacePins[spaces[0]] == onLG)
        #expect(core.spacePins[spaces[1]] == onLaptop)
    }

    /// Desk knows LG + laptop; only the laptop is connected, held
    /// by no profile, while Desk runs with the suggestion.
    @Test("the connected set at a new count takes the live profile")
    func connectedSetAtANewCount() throws {
        let core = try makeCore()
        let spaces = try save(
            core,
            "Desk",
            on: [lg, laptop],
            order: [lg, laptop],
            pins: [slot(2, 1), slot(2, 2)]
        )
        core.execute("load_profile", args: [.string("Desk")])
        core.handle(.displaysChanged([laptop]))
        #expect(core.profiles.currentName == "Desk")
        let one = [laptop.fingerprint]
        #expect(
            core.claimableMonitorSetGroups(for: "Desk").map(\.count) == [1]
        )
        let released = try core.claimMonitorSet(one, for: "Desk")
        #expect(released.isEmpty)
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.screenCounts == [1, 2])
        let pins = desk.spaceMonitorMap.view(count: 1)
        #expect(pins[spaces[0]] == slot(1, 1))
        #expect(pins[spaces[1]] == slot(1, 1))
        #expect(!core.profiles.isDirty)
        let key = ScreenAreaKey(fingerprint: laptop.fingerprint).description
        #expect(core.spacePins[spaces[0]] == key)
        #expect(core.spacePins[spaces[1]] == key)
    }

    @Test("an empty pick is refused and stores nothing")
    func emptyPickIsRefused() throws {
        let core = try makeCore()
        try save(core, "Desk", on: [lg, laptop], order: [lg, laptop])
        let before = try core.profiles.read(name: "Desk")
        #expect(throws: ProfileSaveError.self) {
            try core.claimMonitorSet([], for: "Desk")
        }
        #expect(try core.profiles.read(name: "Desk") == before)
    }

    @Test("the Starter gives its setup up like any holder")
    func starterIsASource() throws {
        let core = try makeCore()
        try save(
            core,
            "Starter",
            on: [dell, lg, laptop],
            order: [dell, lg, laptop]
        )
        var starter = try core.profiles.read(name: "Starter")
        starter.isStarterSetup = true
        try core.profiles.write(starter)
        try save(core, "Desk", on: [lg, laptop], order: [lg, laptop])
        let three = [dell, lg, laptop].map(\.fingerprint)
        let groups = core.claimableMonitorSetGroups(for: "Desk")
        #expect(
            groups.first { $0.count == 3 }?.sets.map(\.owner)
                == ["Starter"]
        )
        let released = try core.claimMonitorSet(three, for: "Desk")
        #expect(released == ["Starter"])
        let after = try core.profiles.read(name: "Starter")
        #expect(after.isStarterSetup)
        #expect(after.isDormant)
        #expect(after.knows(count: 3))
    }

    /// Desk holds a 2-screen set and keeps 3 dormant; other
    /// profiles hold sets of 1, 2, 3 and 4 screens. The known
    /// counts come first, so a plain ascending sort fails.
    @Test("groups: known counts first, then the others, ascending")
    func groupOrder() throws {
        let core = try makeCore()
        let saves: [(String, [Display])] = [
            ("Desk", [dell, lg, laptop]),
            ("Lab", [dell, lg, laptop]),
            ("Wall", [dell, lg, laptop, wide]),
            ("Home", [lg, wide]),
            ("Desk", [lg, laptop]),
            ("Solo", [laptop]),
        ]
        for (name, displays) in saves {
            try save(core, name, on: displays, order: displays)
        }
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.screenCounts == [2, 3])
        let groups = core.claimableMonitorSetGroups(for: "Desk")
        #expect(groups.map(\.count) == [2, 3, 1, 4])
        #expect(groups.map(\.known) == [true, true, false, false])
        // Desk's own set is never offered.
        let own = MonitorSet(monitors: [lg, laptop].map(\.fingerprint))
        #expect(
            !groups.flatMap(\.sets).contains {
                MonitorSet(monitors: $0.monitors).sortedKey == own.sortedKey
            }
        )
    }
}
