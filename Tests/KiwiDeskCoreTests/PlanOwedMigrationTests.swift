import Foundation
import Testing

@testable import KiwiDeskCore

/// A profile written before #3805 is stamped `plan_owed` — the screen
/// counts of two or more at which the numbered plan placed a Space —
/// by its own step, read off the step's bytes since the next step
/// (`migratingPlanCrossed`, #3810) crosses the debt and drops it;
/// `PlanCrossedMigrationTests` takes a format-47 file through
/// `ConfigMigration.migrated`. Fixtures are the encoder's output
/// with the old Main list put in, re-stamped to format 47.
@Suite("Plan owed migration (#3805)")
struct PlanOwedMigrationTests {
    static let screens = ["A:1000x800", "B:1200x900"]

    private func key(_ number: Int) -> ScreenSlotKey {
        ScreenSlotKey(count: 2, number: number)!
    }

    private func profile(
        pins: ScreenPins,
        spaces: [SpaceID] = ["1", "2", "3"]
    ) -> Profile {
        Profile(
            name: "Desk",
            monitorSets: [MonitorSet(monitors: Self.screens)],
            spaceMonitorMap: pins,
            spaces: spaces,
            spaceModes: Dictionary(
                uniqueKeysWithValues: spaces.map { ($0, LayoutMode.bsp) }
            ),
            settings: TilingSettings(),
            savedAt: Date(timeIntervalSince1970: 1_780_000_000)
        )
    }

    private func legacy(
        _ profile: Profile,
        mains: [String] = []
    ) throws -> [String: Any] {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        var root = try #require(
            JSONSerialization.jsonObject(with: encoder.encode(profile))
                as? [String: Any]
        )
        if !mains.isEmpty { root["main_spaces"] = mains }
        root["format"] = 47
        return root
    }

    /// `root` as the #3805 step alone leaves it.
    private func migrated(_ root: [String: Any]) throws -> [String: Any] {
        let data = try JSONSerialization.data(withJSONObject: root)
        let out = ConfigMigration.migratingPlanOwed(data) ?? data
        return try #require(
            JSONSerialization.jsonObject(with: out) as? [String: Any]
        )
    }

    @Test("an unpinned Space owes its count; the Main list is kept")
    func unpinnedOwes() throws {
        let root = try legacy(
            profile(pins: ScreenPins(["1": key(1)])),
            mains: ["2"]
        )
        let out = try migrated(root)
        #expect(out["plan_owed"] as? [Int] == [2])
        #expect(out["main_spaces"] as? [String] == ["2"])
    }

    @Test("every Space pinned and no Main list owes nothing")
    func fullyPinnedOwesNothing() throws {
        let root = try legacy(
            profile(
                pins: ScreenPins(["1": key(1), "2": key(2), "3": key(2)])
            )
        )
        let out = try migrated(root)
        #expect(out["plan_owed"] == nil)
        #expect(out["main_spaces"] == nil)
    }

    @Test("a one-screen profile owes nothing, and drops its Main list")
    func oneScreenOwesNothing() throws {
        var single = profile(pins: ScreenPins())
        single = Profile(
            name: single.name,
            monitorSets: [MonitorSet(monitors: ["A:1000x800"])],
            spaces: single.orderedSpaces,
            spaceModes: single.spaceModes,
            settings: TilingSettings(),
            savedAt: single.savedAt
        )
        let out = try migrated(try legacy(single, mains: ["1"]))
        #expect(out["plan_owed"] == nil)
        #expect(out["main_spaces"] == nil)
    }

    @Test("an unowed file's Main list leaves the bytes")
    func unowedDropsMainBytes() throws {
        let root = try legacy(
            Profile(
                name: "Desk",
                monitorSets: [MonitorSet(monitors: ["A:1000x800"])],
                spaces: ["1"],
                spaceModes: ["1": .bsp],
                settings: TilingSettings()
            ),
            mains: ["1"]
        )
        let out = try migrated(root)
        #expect(out["main_spaces"] == nil)
        #expect(out["plan_owed"] == nil)
    }

    @Test("a Main list owes its count with every Space pinned")
    func mainListOwes() throws {
        let root = try legacy(
            profile(
                pins: ScreenPins(["1": key(1), "2": key(2), "3": key(2)])
            ),
            mains: ["2"]
        )
        #expect(try migrated(root)["plan_owed"] as? [Int] == [2])
    }

    @Test("a set alone names an owed count")
    func setNamesTheCount() throws {
        let root = try legacy(profile(pins: ScreenPins()))
        #expect(try migrated(root)["plan_owed"] as? [Int] == [2])
    }

    /// A pin at another count does not place a Space at this one.
    @Test("a pin counts only at its own count")
    func pinIsPerCount() throws {
        let three = ["A:1000x800", "B:1200x900", "C:800x600"]
        let wide = ScreenSlotKey(count: 3, number: 3)!
        var pins = ScreenPins(["1": key(1), "3": key(2)])
        for space: SpaceID in ["1", "2", "3"] { pins.pin(space, to: wide) }
        let root = try legacy(
            Profile(
                name: "Desk",
                monitorSets: [
                    MonitorSet(monitors: Self.screens),
                    MonitorSet(monitors: three),
                ],
                spaceMonitorMap: pins,
                spaces: ["1", "2", "3"],
                spaceModes: ["1": .bsp, "2": .bsp, "3": .bsp],
                settings: TilingSettings()
            )
        )
        #expect(try migrated(root)["plan_owed"] as? [Int] == [2])
    }

    @Test("a backup's inline profiles are stamped too")
    func bundleIsStamped() throws {
        let inline = try legacy(
            profile(pins: ScreenPins(["1": key(1)])),
            mains: ["2"]
        )
        let bundle: [String: Any] = [
            "format": 60,
            SetupBundle.shapeMarker: "test",
            "profiles": [inline],
        ]
        let data = try JSONSerialization.data(withJSONObject: bundle)
        let out = try #require(ConfigMigration.migratingPlanOwed(data))
        let root = try #require(
            JSONSerialization.jsonObject(with: out) as? [String: Any]
        )
        let profiles = try #require(root["profiles"] as? [[String: Any]])
        #expect(profiles.first?["plan_owed"] as? [Int] == [2])
        #expect(profiles.first?["main_spaces"] as? [String] == ["2"])
    }

    /// The step stands down at the format it introduced, for a
    /// profile and for a bundle carrying one inline.
    @Test("a file at the step's format is never stamped again")
    func currentStandsDown() throws {
        var root = try legacy(profile(pins: ScreenPins()))
        root["format"] = ConfigMigration.planOwedProfileFormat
        let data = try JSONSerialization.data(withJSONObject: root)
        #expect(ConfigMigration.migratingPlanOwed(data) == nil)
        let bundle: [String: Any] = [
            "format": ConfigMigration.planOwedBundleFormat,
            SetupBundle.shapeMarker: "test",
            "profiles": [try legacy(profile(pins: ScreenPins()))],
        ]
        let bytes = try JSONSerialization.data(withJSONObject: bundle)
        #expect(ConfigMigration.migratingPlanOwed(bytes) == nil)
    }
}
