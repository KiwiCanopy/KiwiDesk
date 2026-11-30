import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The profile verbs across screen counts (#3644 ▸ lane 9), driven
/// through `execute`: the lists report each profile's counts,
/// `set_default_profile` takes a count, and `save_profile` and
/// `load_profile` work on a count the profile does not know.
@Suite("Profile verbs across screen counts (#3644)", .serialized)
@MainActor
struct ProfileVerbScreenCountTests {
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

    /// "Desk" saved on LG + laptop, its first Space pinned to the
    /// LG (Screen 1) and its second to the laptop; the laptop is
    /// then the only screen, a count Desk has never seen.
    private func deskOnTheLaptop() throws -> (
        KiwiCore, lgSpace: SpaceID, laptopSpace: SpaceID
    ) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3644-l9-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([lg, laptop]))
        try #require(
            core.execute("save_profile", args: [.string("Desk")]).isSuccess
        )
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
        core.handle(.displaysChanged([laptop]))
        return (core, spaces[0], spaces[1])
    }

    private func field(_ row: JSONValue, _ key: String) -> JSONValue? {
        guard case .object(let fields) = row else { return nil }
        return fields[key]
    }

    private func counts(_ value: JSONValue?) -> [Int] {
        guard case .array(let items)? = value else { return [] }
        return items.compactMap(\.intValue)
    }

    @Test("list_profiles names each profile with its screen counts")
    func listProfilesReportsCounts() throws {
        let (core, _, _) = try deskOnTheLaptop()
        try #require(
            core.execute("save_profile", args: [.string("Desk")]).isSuccess
        )
        let reply = core.execute("list_profiles")
        guard case .array(let rows)? = reply.data else {
            Issue.record("list_profiles answered no rows")
            return
        }
        let desk = try #require(
            rows.first { field($0, "name") == .string("Desk") }
        )
        #expect(counts(field(desk, "screen_counts")) == [1, 2])
    }

    @Test("list_monitor_sets carries the holder's screen counts")
    func listMonitorSetsReportsCounts() throws {
        let (core, _, _) = try deskOnTheLaptop()
        let reply = core.execute("list_monitor_sets")
        guard case .array(let rows)? = reply.data else {
            Issue.record("list_monitor_sets answered no rows")
            return
        }
        let row = try #require(rows.first)
        #expect(field(row, "profile") == .string("Desk"))
        #expect(counts(field(row, "screen_counts")) == [2])
    }

    @Test("save_profile on an unknown count adds it")
    func saveAddsTheCount() throws {
        let (core, lgSpace, _) = try deskOnTheLaptop()
        let saved = core.execute("save_profile", args: [.string("Desk")])
        #expect(saved.isSuccess, "\(saved.error ?? "")")
        let desk = try core.profiles.read(name: "Desk")
        #expect(desk.screenCounts == [1, 2])
        #expect(
            desk.spaceMonitorMap.view(count: 1)[lgSpace]
                == ScreenSlotKey(count: 1, number: 1)
        )
    }

    @Test("load_profile on an unknown count places the suggestion")
    func loadAppliesTheSuggestion() throws {
        let (core, lgSpace, laptopSpace) = try deskOnTheLaptop()
        core.spacePins = [:]
        let loaded = core.execute("load_profile", args: [.string("Desk")])
        #expect(loaded.isSuccess, "\(loaded.error ?? "")")
        let screen1 = ScreenAreaKey(fingerprint: laptop.fingerprint)
            .description
        #expect(core.spacePins[lgSpace] == screen1)
        #expect(core.spacePins[laptopSpace] == screen1)
        // The load stores nothing: Desk still knows two screens.
        #expect(try core.profiles.read(name: "Desk").screenCounts == [2])
    }

    @Test("set_default_profile files under the count it is given")
    func defaultTakesACount() throws {
        let (core, _, _) = try deskOnTheLaptop()
        let set = core.execute(
            "set_default_profile",
            args: [.string("Desk"), .number(3)]
        )
        #expect(set.isSuccess, "\(set.error ?? "")")
        #expect(core.profiles.defaultProfile(count: 3)?.name == "Desk")
        #expect(core.profiles.defaultProfile(count: 1) == nil)
        guard case .array(let rows)? = core.execute("list_profiles").data,
            let desk = rows.first(where: {
                field($0, "name") == .string("Desk")
            })
        else {
            Issue.record("list_profiles answered no Desk row")
            return
        }
        #expect(counts(field(desk, "default_counts")) == [3])
    }

    @Test("set_default_profile with no count files under the connected one")
    func defaultTakesTheConnectedCount() throws {
        let (core, _, _) = try deskOnTheLaptop()
        let set = core.execute("set_default_profile", args: [.string("Desk")])
        #expect(set.isSuccess, "\(set.error ?? "")")
        #expect(core.profiles.defaultProfile(count: 1)?.name == "Desk")
    }

    @Test("a nil or blank name clears the count's default")
    func blankNameClears() throws {
        let (core, _, _) = try deskOnTheLaptop()
        for blank: JSONValue in [.null, .string("")] {
            try core.setDefaultProfile("Desk", count: 2)
            let cleared = core.execute(
                "set_default_profile",
                args: [blank, .number(2)]
            )
            #expect(cleared.isSuccess, "\(cleared.error ?? "")")
            #expect(core.profiles.defaultProfile(count: 2) == nil)
        }
    }

    @Test("a blank name with no count clears the connected count's")
    func blankNameClearsTheConnectedCount() throws {
        let (core, _, _) = try deskOnTheLaptop()
        try core.setDefaultProfile("Desk", count: 1)
        try core.setDefaultProfile("Desk", count: 2)
        let cleared = core.execute("set_default_profile", args: [.null])
        #expect(cleared.isSuccess, "\(cleared.error ?? "")")
        #expect(core.profiles.defaultProfile(count: 1) == nil)
        #expect(core.profiles.defaultProfile(count: 2)?.name == "Desk")
    }

    @Test("Lua's nil name reaches the clear")
    func luaNilClears() throws {
        let (core, _, _) = try deskOnTheLaptop()
        core.loadConfig()
        try core.setDefaultProfile("Desk", count: 2)
        let lua = try #require(core.lua)
        let ran = lua.run("KiwiDesk.set_default_profile(nil, 2)")
        if case .failure(let error) = ran {
            Issue.record("Lua refused the clear: \(error)")
        }
        #expect(core.profiles.defaultProfile(count: 2) == nil)
    }

    @Test("a blank name with a bad count clears nothing")
    func blankNameRefusesABadCount() throws {
        let (core, _, _) = try deskOnTheLaptop()
        try core.setDefaultProfile("Desk", count: 1)
        for bad: JSONValue in [.number(0), .number(1.5), .string("two")] {
            let set = core.execute(
                "set_default_profile",
                args: [.string(""), bad]
            )
            #expect(!set.isSuccess, "accepted \(bad)")
        }
        #expect(core.profiles.defaultProfile(count: 1)?.name == "Desk")
    }

    @Test("set_default_profile refuses a count below one")
    func defaultRefusesNoScreens() throws {
        let (core, _, _) = try deskOnTheLaptop()
        for bad: JSONValue in [.number(0), .number(1.5), .string("two")] {
            let set = core.execute(
                "set_default_profile",
                args: [.string("Desk"), bad]
            )
            #expect(!set.isSuccess, "accepted \(bad)")
        }
        #expect(core.profiles.defaultIDs.isEmpty)
    }
}
