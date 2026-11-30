import Foundation
import Testing

@testable import KiwiDeskCore

/// A profile's screen numbers gain its screen count (#3644), at each
/// reader of the shape — a profile file and a backup's `profiles[]`,
/// through `ConfigMigration.migrated` from the format the last
/// release shipped. Fixtures are the encoder's output with the count
/// taken back out of every key, the pins unwrapped and the format
/// re-stamped, so a migrated file must decode to the very profile the
/// encoder started from: a single-count profile loads as before.
@Suite("Screen numbers onto counts (#3644)")
struct SlotsOntoCountsMigrationTests {
    static let screens = ["A:1000x800", "B:1200x900"]

    private func key(_ number: Int, _ area: Int = 0) -> ScreenSlotKey {
        ScreenSlotKey(count: 2, number: number, areaID: area)!
    }

    /// A two-screen profile with a value in every number-keyed map.
    private func profile() -> Profile {
        var settings = TilingSettings()
        settings.displayAreas[key(1).description] = ScreenShares(
            areas: [
                ScreenArea(id: 0, x: 0, y: 0, w: 500, h: 1000),
                ScreenArea(id: 1, x: 500, y: 0, w: 500, h: 1000),
            ]
        )
        settings.spaceBarStyle.edgeOverride[key(2).description] = .bottom
        settings.appBarStyle.edgeOverride[key(1, 1).description] = .left
        settings.kiwishelf.pocketEdges.edgeOverride[key(2).description] =
            .right
        settings.spaceBarStyle.visibilityOverride[key(1, 1).description] =
            .hidden
        settings.monocle.appBar.visibilityOverride[
            key(2).description
        ] = .auto
        settings.scrolling.appBar.visibilityOverride[
            key(1).description
        ] = .hidden
        return Profile(
            name: "Desk",
            monitorSets: [MonitorSet(monitors: Self.screens)],
            spaceMonitorMap: ScreenPins([
                "1": key(1),
                "2": key(1, 1),
                "3": key(2),
            ]),
            spaceModes: ["1": .bsp, "2": .bsp, "3": .bsp],
            settings: settings,
            savedAt: Date(timeIntervalSince1970: 1_780_000_000)
        )
    }

    private func encoded(_ value: some Encodable) throws -> [String: Any] {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try #require(
            JSONSerialization.jsonObject(with: encoder.encode(value))
                as? [String: Any]
        )
    }

    private func data(_ root: [String: Any]) throws -> Data {
        try JSONSerialization.data(
            withJSONObject: root,
            options: [.prettyPrinted, .sortedKeys]
        )
    }

    private func decoded<T: Decodable>(_ type: T.Type, _ data: Data) throws
        -> T
    {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(type, from: data)
    }

    /// `C/N…` back to format 46's `N…`, anywhere in a key.
    private static func uncounted(_ raw: String) -> String {
        guard let slot = ScreenSlotKey(parsing: raw) else { return raw }
        return ScreenSlotKey.typedSpelling(slot.number, areaID: slot.areaID)
    }

    /// `node` with every map's counted keys uncounted and every pin
    /// list unwrapped: the shape format 46 wrote.
    private static func legacy(_ node: Any) -> Any {
        if let list = node as? [Any] { return list.map(legacy) }
        guard let map = node as? [String: Any] else { return node }
        var out: [String: Any] = [:]
        for (key, value) in map {
            if key == "space_monitor_map", let pins = value as? [String: Any] {
                out[key] = pins.mapValues { pin -> Any in
                    ((pin as? [String])?.first).map(uncounted) ?? pin
                }
            } else {
                out[uncounted(key)] = legacy(value)
            }
        }
        return out
    }

    private func legacyProfile(_ profile: Profile) throws -> [String: Any] {
        var root = try #require(
            Self.legacy(try encoded(profile)) as? [String: Any]
        )
        root["format"] = 46
        return root
    }

    @Test("a migrated profile decodes to the profile it was")
    func profileLoadsAsBefore() throws {
        let original = profile()
        let root = try legacyProfile(original)
        // The fixture carries no count: it is format 46's shape.
        let stale = try data(root)
        #expect(
            String(decoding: stale, as: UTF8.self).contains("\"2/") == false
        )
        #expect(throws: (any Error).self) {
            _ = try self.decoded(Profile.self, stale)
        }
        let out = try #require(ConfigMigration.migrated(stale))
        let migrated = try decoded(Profile.self, out)
        #expect(migrated == original)
    }

    @Test("its pins reach the screens they reached at format 46")
    func runtimeIsUnchanged() throws {
        let out = try #require(
            ConfigMigration.migrated(data(legacyProfile(profile())))
        )
        let migrated = try decoded(Profile.self, out)
        let order = ScreenOrder(Self.screens)
        #expect(
            order.runtime(migrated.spaceMonitorMap) == [
                "1": "A:1000x800",
                "2": "A:1000x800#1",
                "3": "B:1200x900",
            ]
        )
        #expect(
            ScreenOrder(["A:1000x800"]).runtime(migrated.spaceMonitorMap)
                .isEmpty
        )
    }

    @Test("a dormant profile keeps its count as screen_counts")
    func dormantCrosses() throws {
        var root = try encoded(
            Profile(
                name: "Away",
                monitorSets: [],
                screenCounts: [2],
                spaceModes: ["1": .bsp],
                settings: TilingSettings(),
                savedAt: Date(timeIntervalSince1970: 1_780_000_000)
            )
        )
        #expect(root["screen_counts"] as? [Int] == [2])
        root["screen_counts"] = nil
        root["monitor_count"] = 2
        root["space_monitor_map"] = ["1": "2"]
        root["format"] = 46
        let out = try #require(ConfigMigration.migrated(data(root)))
        let migrated = try #require(
            JSONSerialization.jsonObject(with: out) as? [String: Any]
        )
        #expect(migrated["monitor_count"] == nil)
        #expect(migrated["screen_counts"] as? [Int] == [2])
        let profile = try decoded(Profile.self, out)
        #expect(profile.isDormant && profile.knows(count: 2))
        #expect(profile.spaceMonitorMap.view(count: 2) == ["1": key(2)])
    }

    @Test("a number past the count waits for that many screens")
    func pastTheCountWaits() {
        #expect(ConfigMigration.counted("3", count: 2) == "3/3")
        #expect(ConfigMigration.counted("2#4", count: 2) == "2/2#4")
        #expect(ConfigMigration.counted("x", count: 2) == "x")
        #expect(ConfigMigration.counted("01", count: 2) == "01")
        #expect(ConfigMigration.counted("1#0", count: 2) == "1#0")
    }

    /// Empty maps hold no number, so a file with nothing else to
    /// cross is left as written.
    @Test("a profile with only empty maps is not rewritten")
    func emptyMapsStandDown() throws {
        var root = try legacyProfile(
            Profile(
                name: "Empty",
                monitorSets: [MonitorSet(monitors: Self.screens)],
                spaceModes: ["1": .bsp],
                settings: TilingSettings(),
                savedAt: Date(timeIntervalSince1970: 1_780_000_000)
            )
        )
        root["space_monitor_map"] = [String: Any]()
        var settings = try #require(root["settings"] as? [String: Any])
        settings["display_areas"] = [String: Any]()
        var bar = settings["space_bar"] as? [String: Any] ?? [:]
        bar["edge_override"] = [String: Any]()
        settings["space_bar"] = bar
        root["settings"] = settings
        let stale = try data(root)
        #expect(ConfigMigration.migratingSlotsOntoCounts(stale) == nil)
    }

    /// A profile saved while no screen was known has no count to
    /// read, so each number lands at its own, as one past the count
    /// does, and the file still decodes.
    @Test("a profile with no count crosses each number at its own")
    func countlessCrosses() throws {
        var settings = TilingSettings()
        let one = try #require(ScreenSlotKey(count: 1, number: 1))
        settings.spaceBarStyle.edgeOverride[one.description] = .left
        let original = Profile(
            name: "Bare",
            monitorSets: [MonitorSet(monitors: [])],
            spaceMonitorMap: ScreenPins(["2": one]),
            spaceModes: ["2": .bsp],
            settings: settings,
            savedAt: Date(timeIntervalSince1970: 1_780_000_000)
        )
        let out = try #require(
            ConfigMigration.migrated(data(legacyProfile(original)))
        )
        #expect(try decoded(Profile.self, out) == original)
    }

    @Test("a backup's profiles cross")
    func bundleCrosses() throws {
        let original = profile()
        var bundle = try encoded(
            SetupBundle(
                writtenBy: "test",
                config: GuiConfig(),
                profiles: [original],
                palettes: []
            )
        )
        var profiles = try #require(bundle["profiles"] as? [[String: Any]])
        profiles[0] = try #require(Self.legacy(profiles[0]) as? [String: Any])
        bundle["profiles"] = profiles
        bundle["format"] = 58
        let out = try #require(ConfigMigration.migrated(data(bundle)))
        let restored = try decoded(SetupBundle.self, out)
        #expect(restored.profiles == [original])
    }

    @Test("a file at the format stands down")
    func currentFileStandsDown() throws {
        var root = try encoded(profile())
        root["format"] = ConfigMigration.slotCountsProfileFormat
        #expect(
            ConfigMigration.migratingSlotsOntoCounts(try data(root)) == nil
        )
    }
}
