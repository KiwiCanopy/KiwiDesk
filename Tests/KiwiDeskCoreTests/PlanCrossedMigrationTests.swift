import Foundation
import Testing

@testable import KiwiDeskCore

/// What #3805's crossing still owed is crossed in the bytes, and the
/// debt leaves the file (#3810): at an owed count a pinned Space keeps
/// its pin, an unpinned Main-list Space follows main, and any other
/// Space is pinned to the frozen plan's screen, main first, unless that
/// is main. Through `ConfigMigration.migrated` from the format 6.1.0
/// shipped (48) and the one before it (47). Fixtures are the encoder's
/// output with the debt put in and the stamp taken back.
@Suite("Plan crossed migration (#3810)")
struct PlanCrossedMigrationTests {
    static let two = ["A:1000x800", "B:1200x900"]
    static let three = ["A:1000x800", "B:1200x900", "C:800x600"]

    private func key(_ count: Int, _ number: Int) -> ScreenSlotKey {
        ScreenSlotKey(count: count, number: number)!
    }

    private func profile(
        sets: [[String]] = [two],
        pins: ScreenPins = ScreenPins(),
        spaces: [SpaceID] = ["1", "5", "6", "7", "8"]
    ) -> Profile {
        Profile(
            name: "Desk",
            monitorSets: sets.map { MonitorSet(monitors: $0) },
            spaceMonitorMap: pins,
            spaces: spaces,
            spaceModes: Dictionary(
                uniqueKeysWithValues: spaces.map { ($0, LayoutMode.bsp) }
            ),
            settings: TilingSettings(),
            savedAt: Date(timeIntervalSince1970: 1_780_000_000)
        )
    }

    /// `profile` as format `format` stored it, owing `owed` with
    /// `mains` on the Main list.
    private func stored(
        _ profile: Profile,
        owed: [Int]?,
        mains: [String] = [],
        format: Int = 48
    ) throws -> [String: Any] {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        var root = try #require(
            JSONSerialization.jsonObject(with: encoder.encode(profile))
                as? [String: Any]
        )
        if let owed { root["plan_owed"] = owed }
        if !mains.isEmpty { root["main_spaces"] = mains }
        root["format"] = format
        return root
    }

    private func migratedBytes(
        _ root: [String: Any]
    ) throws -> [String: Any] {
        let data = try JSONSerialization.data(withJSONObject: root)
        let out = try #require(ConfigMigration.migrated(data))
        return try #require(
            JSONSerialization.jsonObject(with: out) as? [String: Any]
        )
    }

    private func migrated(_ root: [String: Any]) throws -> Profile {
        let data = try JSONSerialization.data(
            withJSONObject: try migratedBytes(root)
        )
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Profile.self, from: data)
    }

    @Test("an owed count is crossed by the plan, and the debt leaves")
    func owedCountCrosses() throws {
        let root = try stored(
            profile(pins: ScreenPins(["7": key(2, 1)])),
            owed: [2],
            mains: ["6"]
        )
        let bytes = try migratedBytes(root)
        #expect(bytes["plan_owed"] == nil)
        #expect(bytes["main_spaces"] == nil)
        let pinBytes = bytes["space_monitor_map"] as? [String: [String]]
        #expect(pinBytes?["7"] == ["2/1"], "a pin gains no second key")
        let view = try migrated(root).spaceMonitorMap.view(count: 2)
        #expect(view["1"] == nil, "the plan's main screen follows main")
        #expect(view["5"] == key(2, 2))
        #expect(view["8"] == key(2, 2))
        #expect(view["6"] == nil, "a Main-list Space follows main")
        #expect(view["7"] == key(2, 1), "a pin outranks the plan")
    }

    @Test("a pinned Main-list Space keeps its pin")
    func pinnedMainKeeps() throws {
        let root = try stored(
            profile(pins: ScreenPins(["6": key(2, 2)])),
            owed: [2],
            mains: ["6"]
        )
        let view = try migrated(root).spaceMonitorMap.view(count: 2)
        #expect(view["6"] == key(2, 2))
    }

    @Test("three screens take the plan's three-screen split")
    func threeScreens() throws {
        let root = try stored(
            profile(sets: [Self.three]),
            owed: [3]
        )
        let view = try migrated(root).spaceMonitorMap.view(count: 3)
        #expect(view["1"] == nil)
        #expect(view["5"] == key(3, 2))
        #expect(view["7"] == key(3, 2))
        #expect(view["8"] == key(3, 3))
    }

    /// A pin at another count neither blocks this count's crossing nor
    /// leaves; a count not owed is not crossed.
    @Test("each count crosses alone")
    func perCount() throws {
        var pins = ScreenPins()
        pins.pin("5", to: key(3, 1))
        let root = try stored(
            profile(sets: [Self.two, Self.three], pins: pins),
            owed: [2]
        )
        let pinsOut = try migrated(root).spaceMonitorMap
        #expect(pinsOut.view(count: 2)["5"] == key(2, 2))
        #expect(pinsOut.view(count: 3)["5"] == key(3, 1))
        #expect(pinsOut.view(count: 3)["8"] == nil)
    }

    /// A Space id stored as an integer is the same Space (AGENTS.md
    /// §5), on the Main list and in the Space list alike.
    @Test("integer-spelled Space ids cross as their strings")
    func integerIDs() throws {
        var root = try stored(profile(), owed: [2])
        root["spaces"] = [1, 5, 6, 7, 8]
        root["main_spaces"] = [6]
        let pins = try migrated(root).spaceMonitorMap.view(count: 2)
        #expect(pins["5"] == key(2, 2))
        #expect(pins["6"] == nil, "a Main-list Space follows main")
    }

    @Test("a file the #3805 step never saw is stamped, then crossed")
    func fromFormat47() throws {
        let root = try stored(profile(), owed: nil, format: 47)
        let bytes = try migratedBytes(root)
        #expect(bytes["plan_owed"] == nil)
        let view = try migrated(root).spaceMonitorMap.view(count: 2)
        #expect(view["5"] == key(2, 2))
        #expect(view["1"] == nil)
    }

    @Test("a backup's inline profiles are crossed too")
    func bundleIsCrossed() throws {
        let inline = try stored(profile(), owed: [2], mains: ["6"])
        let bundle: [String: Any] = [
            "format": 61,
            SetupBundle.shapeMarker: "test",
            "profiles": [inline],
        ]
        let root = try migratedBytes(bundle)
        let profiles = try #require(root["profiles"] as? [[String: Any]])
        let first = try #require(profiles.first)
        #expect(first["plan_owed"] == nil)
        #expect(first["main_spaces"] == nil)
        let pins = try #require(
            first["space_monitor_map"] as? [String: [String]]
        )
        #expect(pins["5"] == ["2/2"])
        #expect(pins["6"] == nil)
    }

    /// The step stands down at the format it introduced, for a profile
    /// and for a bundle carrying one inline.
    @Test("a file at the step's format is never crossed again")
    func currentStandsDown() throws {
        var root = try stored(profile(), owed: [2])
        root["format"] = ConfigMigration.planCrossedProfileFormat
        let data = try JSONSerialization.data(withJSONObject: root)
        #expect(ConfigMigration.migratingPlanCrossed(data) == nil)
        let bundle: [String: Any] = [
            "format": ConfigMigration.planCrossedBundleFormat,
            SetupBundle.shapeMarker: "test",
            "profiles": [try stored(profile(), owed: [2])],
        ]
        let bytes = try JSONSerialization.data(withJSONObject: bundle)
        #expect(ConfigMigration.migratingPlanCrossed(bytes) == nil)
    }

    /// The frozen plan's screens, main first (#53, #3294): two
    /// screens 1–4 / 5–8, three 1–4 / 5–7 / 8–10, each further
    /// screen the next number past 10.
    @Test("the plan's screen per Space and count")
    func planScreens() {
        let cases: [(String, Int, Int?)] = [
            ("1", 1, 1), ("4", 1, 1), ("5", 1, nil),
            ("4", 2, 1), ("5", 2, 2), ("8", 2, 2), ("9", 2, nil),
            ("4", 3, 1), ("5", 3, 2), ("7", 3, 2), ("8", 3, 3),
            ("10", 3, 3), ("11", 3, nil),
            ("8", 4, 3), ("11", 4, 4), ("12", 4, nil),
            ("7", 5, 2), ("10", 5, 3), ("11", 5, 4), ("12", 5, 5),
            ("web", 2, nil),
        ]
        for (space, count, screen) in cases {
            #expect(
                ConfigMigration.planScreen(of: space, count: count)
                    == screen,
                "Space \(space) at \(count)"
            )
        }
    }
}
