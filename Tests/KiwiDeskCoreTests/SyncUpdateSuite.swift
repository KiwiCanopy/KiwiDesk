import Foundation
import Testing

@testable import KiwiDeskCore

/// A Mac and the folder it follows.
@MainActor
struct SyncUpdateDesk {
    let core: KiwiCore
    let folder: URL
    var config: URL { core.configDirectory }
}

/// What the suites over an update on a followed folder share (#4611):
/// files as the last release stored them, and the boot's own steps.
@MainActor
protocol SyncUpdateSuite {}

extension SyncUpdateSuite {
    /// What 6.4.0 wrote.
    static var guiFormat: Int { 32 }
    static var profileFormat: Int { 52 }

    static var work: String { "profiles/Work.json" }
    static var spare: String { "profiles/Spare.json" }

    func temporary(_ name: String) -> URL {
        testTemporaryDirectory.appendingPathComponent(
            "kiwi-sync-update-\(name)-\(UUID().uuidString)"
        )
    }

    /// `value` as the last release stored it: today's encoding under
    /// that release's format, so the real migration runs over it.
    func stored(_ value: some Encodable, format: Int) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        var root = try #require(
            JSONSerialization.jsonObject(with: encoder.encode(value))
                as? [String: Any]
        )
        root["format"] = format
        return try JSONSerialization.data(
            withJSONObject: root,
            options: [.prettyPrinted, .sortedKeys]
        )
    }

    func profile(_ name: String) -> Profile {
        Profile(
            id: ProfileID(raw: "id-\(name)"),
            name: name,
            monitorSets: [MonitorSet(monitors: ["\(name):100x100"])],
            spaceModes: [:],
            settings: TilingSettings(),
            savedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }

    func setup(_ floatRules: [String] = []) throws -> [String: Data] {
        var config = GuiConfig()
        config.floatRules = floatRules
        return [
            "gui.json": try stored(config, format: Self.guiFormat),
            "init.lua": Data("-- mine\n".utf8),
            Self.work: try stored(
                profile("Work"),
                format: Self.profileFormat
            ),
            Self.spare: try stored(
                profile("Spare"),
                format: Self.profileFormat
            ),
        ]
    }

    func write(_ files: [String: Data], in root: URL) throws {
        for (path, data) in files {
            let url = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: url)
        }
    }

    func read(_ path: String, in root: URL) -> Data? {
        try? Data(contentsOf: root.appendingPathComponent(path))
    }

    /// A Mac that holds `files`, in step with a folder that does.
    func inStep(_ files: [String: Data]) throws -> SyncUpdateDesk {
        let folder = temporary("folder")
        let config = temporary("config")
        try write(files, in: folder)
        try write(files, in: config)
        let core = core(on: config, following: folder)
        let desk = SyncUpdateDesk(core: core, folder: folder)
        desk.core.agree(on: SyncScan.hashes(in: folder), with: folder)
        return desk
    }

    func core(on config: URL, following folder: URL) -> KiwiCore {
        let core = makeTestCore(configDirectory: config)
        core.onLog = { _ in }
        core.sync.chosenFolder = { folder }
        core.sync.followedFolder = { folder }
        // A setup offered nothing yet: each boot tops it up.
        core.desktopMemory.readLegacyShortcutOffer = { nil }
        return core
    }

    /// The boot's steps over the synced files, in its order.
    func boot(_ core: KiwiCore) {
        core.loadConfigCarryingSync()
        bootTail(core)
    }

    /// The tail's own writes that need no desk, then the first pass.
    func bootTail(_ core: KiwiCore) {
        core.carryingSync { core.topUpShortcutsAtBoot() }
        core.followSyncFolder(core.sync.followedFolder())
    }

    func floatRules(_ desk: SyncUpdateDesk) -> [String]? {
        desk.core.guiConfigStore.load()?.floatRules
    }

    func carried(_ desk: SyncUpdateDesk) -> [String: String]? {
        SyncLedger.load(
            from: desk.core.url(of: .syncLedger),
            for: desk.folder
        )?.carried
    }

    /// What the other Mac put into the folder after its own update.
    func otherMacWrites(_ rules: [String], _ desk: SyncUpdateDesk) throws {
        var config = GuiConfig()
        config.floatRules = rules
        let encoder = JSONEncoder()
        try encoder.encode(config).write(
            to: desk.folder.appendingPathComponent("gui.json")
        )
    }
}
