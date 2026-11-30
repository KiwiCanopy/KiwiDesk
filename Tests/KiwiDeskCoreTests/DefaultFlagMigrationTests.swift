import Foundation
import Testing

@testable import KiwiDeskCore

/// The stored `"default"` flag leaves every profile (#3648), at each
/// reader of the shape — a profile file and a backup's `profiles[]`,
/// through `ConfigMigration.migrated` from the format the last
/// release shipped — and seeds only this Mac's `last_profile`, once,
/// from the flags the files carried at launch. Fixtures are the
/// encoder's output with the old key put back and the format
/// re-stamped.
@Suite("Default flag migration (#3648)", .serialized)
@MainActor
struct DefaultFlagMigrationTests {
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

    private func profile(_ name: String, _ screens: [String]) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: screens)],
            spaceModes: ["1": .bsp],
            settings: TilingSettings(),
            savedAt: Date(timeIntervalSince1970: 1_780_000_000)
        )
    }

    /// `profile` as the last release wrote it, flagged.
    private func legacy(_ profile: Profile) throws -> [String: Any] {
        var root = try encoded(profile)
        root["default"] = true
        root["format"] = 45
        return root
    }

    @Test("a profile file loses the flag and nothing else")
    func profileCrosses() throws {
        let root = try legacy(profile("Work", ["A:1x1"]))
        let out = try #require(ConfigMigration.migrated(data(root)))
        let migrated = try #require(
            JSONSerialization.jsonObject(with: out) as? [String: Any]
        )
        #expect(migrated["default"] == nil)
        #expect(migrated["format"] as? Int == Profile.currentFormat)
        var expected = root
        expected["default"] = nil
        expected["format"] = nil
        var got = migrated
        got["format"] = nil
        #expect(
            ConfigMigration.canonical(got)
                == ConfigMigration.canonical(expected)
        )
    }

    @Test("a backup's profiles lose theirs")
    func bundleCrosses() throws {
        var bundle = try encoded(
            SetupBundle(
                writtenBy: "test",
                config: GuiConfig(),
                profiles: [profile("Work", ["A:1x1"])],
                palettes: []
            )
        )
        var profiles = try #require(bundle["profiles"] as? [[String: Any]])
        profiles[0]["default"] = true
        bundle["profiles"] = profiles
        bundle["format"] = 57
        let out = try #require(ConfigMigration.migrated(data(bundle)))
        let migrated = try #require(
            JSONSerialization.jsonObject(with: out) as? [String: Any]
        )
        let first = try #require(
            (migrated["profiles"] as? [[String: Any]])?.first
        )
        #expect(first["default"] == nil)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        #expect(
            try decoder.decode(SetupBundle.self, from: out).profiles.count
                == 1
        )
    }

    @Test("a current file keeps a key named default")
    func currentFileStandsDown() throws {
        var root = try encoded(profile("Work", ["A:1x1"]))
        root["default"] = true
        #expect(
            ConfigMigration.migratingDefaultFlagOut(try data(root)) == nil
        )
    }

    @Test("a current bundle keeps a key named default")
    func currentBundleStandsDown() throws {
        var bundle = try encoded(
            SetupBundle(
                writtenBy: "test",
                config: GuiConfig(),
                profiles: [profile("Work", ["A:1x1"])],
                palettes: []
            )
        )
        var profiles = try #require(bundle["profiles"] as? [[String: Any]])
        profiles[0]["default"] = true
        bundle["profiles"] = profiles
        #expect(
            ConfigMigration.migratingDefaultFlagOut(try data(bundle)) == nil
        )
    }

    private func writeLegacy(_ profiles: [Profile], in dir: URL) throws {
        let folder = dir.appendingPathComponent("profiles")
        try FileManager.default.createDirectory(
            at: folder,
            withIntermediateDirectories: true
        )
        for profile in profiles {
            try data(legacy(profile)).write(
                to: folder.appendingPathComponent("\(profile.name).json")
            )
        }
    }

    /// The crossing: a launch reads the flags before anything strips
    /// them, the first config load seeds the first per count, and
    /// never a default.
    @Test("the first load seeds last used, never a default")
    func launchSeedsLastUsed() throws {
        let dir =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-3648-seed-\(UUID().uuidString)")
        try writeLegacy(
            [
                profile("Zed", ["A:1x1"]),
                profile("Alpha", ["B:1x1"]),
                profile("Pair", ["A:1x1", "B:1x1"]),
            ],
            in: dir
        )
        let core = makeTestCore(configDirectory: dir)
        // A read before the load strips Alpha's flag from its file,
        // so a seed reading the files then would pick Zed.
        _ = try core.profiles.read(name: "Alpha")
        core.loadConfig()
        #expect(core.profiles.lastProfile(count: 1)?.name == "Alpha")
        #expect(core.profiles.lastProfile(count: 2)?.name == "Pair")
        #expect(core.profiles.machineFile().defaultProfiles.isEmpty)
        // Spent once: a second load seeds nothing again.
        try core.profiles.updateMachine { $0.lastProfiles = [:] }
        core.loadConfig()
        #expect(core.profiles.lastProfile(count: 1) == nil)
    }

    @Test("a count this Mac already answers is left alone")
    func seedKeepsAnEntry() throws {
        let dir =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-3648-keep-\(UUID().uuidString)")
        try writeLegacy([profile("Alpha", ["B:1x1"])], in: dir)
        // This Mac already answers one screen with another profile.
        let mine = ProfileID.fresh()
        var file = MachineConfig()
        file.lastProfiles = [1: mine]
        let machine = dir.appendingPathComponent(".machine")
        try FileManager.default.createDirectory(
            at: machine,
            withIntermediateDirectories: true
        )
        try JSONEncoder().encode(file).write(
            to: machine.appendingPathComponent(MachineConfig.fileName)
        )
        let core = makeTestCore(configDirectory: dir)
        #expect(!core.profiles.legacyDefaults.isEmpty)
        core.loadConfig()
        #expect(core.profiles.machineFile().lastProfiles == [1: mine])
    }

    /// The old `match` never loaded a dormant default, so its flag
    /// seeds nothing.
    @Test("a flagged dormant profile seeds nothing")
    func dormantFlagSeedsNothing() throws {
        let dir =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-3648-dormant-\(UUID().uuidString)")
        try writeLegacy(
            [
                Profile(
                    name: "Resting",
                    monitorSets: [],
                    screenCounts: [1],
                    spaceModes: [:],
                    settings: TilingSettings()
                )
            ],
            in: dir
        )
        let core = makeTestCore(configDirectory: dir)
        core.loadConfig()
        #expect(core.profiles.machineFile().lastProfiles.isEmpty)
    }
}
