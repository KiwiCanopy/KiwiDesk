import Foundation
import Testing

@testable import KiwiDeskCore

/// A profile written before #3805 is stamped `plan_owed` — the screen
/// counts of two or more at which the numbered plan placed a Space —
/// at each reader of the shape, through `ConfigMigration.migrated`
/// from the format the last release shipped. Fixtures are the
/// encoder's output with the debt taken back out and the old Main
/// list put in, re-stamped to format 47.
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
        root["plan_owed"] = nil
        if !mains.isEmpty { root["main_spaces"] = mains }
        root["format"] = 47
        return root
    }

    private func migrated(_ root: [String: Any]) throws -> Profile {
        let data = try JSONSerialization.data(withJSONObject: root)
        let out = try #require(ConfigMigration.migrated(data))
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Profile.self, from: out)
    }

    @Test("an unpinned Space owes its count; the Main list is kept")
    func unpinnedOwes() throws {
        let root = try legacy(
            profile(pins: ScreenPins(["1": key(1)])),
            mains: ["2"]
        )
        let out = try migrated(root)
        #expect(out.planOwed == [2])
        #expect(out.planMainSpaces == ["2"])
        #expect(out.owesPlan(count: 2))
        #expect(!out.owesPlan(count: 1))
    }

    @Test("every Space pinned and no Main list owes nothing")
    func fullyPinnedOwesNothing() throws {
        let root = try legacy(
            profile(
                pins: ScreenPins(["1": key(1), "2": key(2), "3": key(2)])
            )
        )
        let out = try migrated(root)
        #expect(out.planOwed == nil)
        #expect(out.planMainSpaces == nil)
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
        #expect(out.planOwed == nil)
        #expect(out.planMainSpaces == nil)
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
        let out = try #require(ConfigMigration.migrated(data))
        let root = try #require(
            JSONSerialization.jsonObject(with: out) as? [String: Any]
        )
        let profiles = try #require(root["profiles"] as? [[String: Any]])
        #expect(profiles.first?["plan_owed"] as? [Int] == [2])
        #expect(profiles.first?["main_spaces"] as? [String] == ["2"])
    }

    @Test("a current file is never stamped again")
    func currentStandsDown() throws {
        var root = try legacy(profile(pins: ScreenPins()))
        root["format"] = Profile.currentFormat
        let data = try JSONSerialization.data(withJSONObject: root)
        #expect(ConfigMigration.migratingPlanOwed(data) == nil)
    }
}
