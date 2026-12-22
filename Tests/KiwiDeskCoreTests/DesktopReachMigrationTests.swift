import Foundation
import Testing

@testable import KiwiDeskCore

/// A stored `sticky.desktop_reach: true` crosses to false once
/// (#4233), in a profile and in every profile a bundle carries. At
/// the step's own format a true is the user's and stays. Fixtures
/// are the encoder's output, re-stamped.
@Suite("Desktop reach migration (#4233)")
struct DesktopReachMigrationTests {
    private static let profileFloor =
        ConfigMigration.desktopReachProfileFormat
    private static let bundleFloor = ConfigMigration.desktopReachBundleFormat

    private static func profile(
        _ name: String = "W",
        reach: Bool,
        format: Int
    ) throws -> [String: Any] {
        var settings = TilingSettings()
        settings.stickyStyle.desktopReach = reach
        let profile = Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: ["A:100x100"])],
            spaceModes: [:],
            settings: settings
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        var root = try #require(
            JSONSerialization.jsonObject(with: encoder.encode(profile))
                as? [String: Any]
        )
        root["format"] = format
        return root
    }

    private static func data(_ root: [String: Any]) throws -> Data {
        try JSONSerialization.data(
            withJSONObject: root,
            options: [.prettyPrinted, .sortedKeys]
        )
    }

    private static func reach(_ profile: [String: Any]) -> Bool? {
        ((profile["settings"] as? [String: Any])?["sticky"]
            as? [String: Any])?["desktop_reach"] as? Bool
    }

    private static func object(_ data: Data) throws -> [String: Any] {
        try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
    }

    /// Through `migrated`, so the registration and the format bump
    /// are held too.
    @Test("a profile's true crosses to false")
    func profileCrosses() throws {
        let old = try Self.data(
            Self.profile(reach: true, format: Self.profileFloor - 1)
        )
        let out = try #require(ConfigMigration.migrated(old))
        #expect(try Self.reach(Self.object(out)) == false)
    }

    @Test("every profile in a bundle crosses")
    func bundleCrosses() throws {
        let format = Self.profileFloor - 1
        let old = try Self.data([
            "format": Self.bundleFloor - 1,
            "writtenBy": "KiwiDesk",
            "profiles": [
                try Self.profile("A", reach: true, format: format),
                try Self.profile("B", reach: false, format: format),
                try Self.profile("C", reach: true, format: format),
            ],
        ])
        let out = try #require(ConfigMigration.migrated(old))
        let profiles = try #require(
            try Self.object(out)["profiles"] as? [[String: Any]]
        )
        #expect(profiles.map(Self.reach) == [false, false, false])
    }

    /// Asked of the step itself: `migrated`'s own gate would skip a
    /// current file and prove nothing about it.
    @Test("a true written at the step's format stays")
    func currentFormatStandsDown() throws {
        let profile = try Self.profile(
            reach: true,
            format: Self.profileFloor
        )
        #expect(
            ConfigMigration.migratingDesktopReachOff(
                try Self.data(profile)
            ) == nil
        )
        let bundle = try Self.data([
            "format": Self.bundleFloor,
            "writtenBy": "KiwiDesk",
            "profiles": [profile],
        ])
        #expect(ConfigMigration.migratingDesktopReachOff(bundle) == nil)
    }

    @Test("a stored false, or no key, is not rewritten")
    func nothingToCross() throws {
        let format = Self.profileFloor - 1
        let off = try Self.profile(reach: false, format: format)
        #expect(
            ConfigMigration.migratingDesktopReachOff(try Self.data(off))
                == nil
        )
        var absent = try Self.profile(reach: true, format: format)
        var settings = try #require(absent["settings"] as? [String: Any])
        settings["sticky"] = nil
        absent["settings"] = settings
        #expect(
            ConfigMigration.migratingDesktopReachOff(try Self.data(absent))
                == nil
        )
    }

    /// One literal changes and nothing else.
    @Test("the file is edited in place")
    func editIsInPlace() throws {
        let old = try Self.data(
            Self.profile(reach: true, format: Self.profileFloor - 1)
        )
        let text = try #require(String(data: old, encoding: .utf8))
        let out = try #require(ConfigMigration.migratingDesktopReachOff(old))
        let edited = try #require(String(data: out, encoding: .utf8))
        try #require(text.contains("\"desktop_reach\" : true"))
        #expect(
            edited
                == text.replacingOccurrences(
                    of: "\"desktop_reach\" : true",
                    with: "\"desktop_reach\" : false"
                )
        )
    }

    @Test("a true set after the crossing survives a write and read")
    func choiceSurvives() throws {
        let current = try Self.data(
            Self.profile(reach: true, format: Profile.currentFormat)
        )
        let read = ConfigMigration.migrated(current) ?? current
        #expect(try Self.reach(Self.object(read)) == true)
    }
}
