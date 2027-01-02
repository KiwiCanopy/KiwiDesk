import Foundation
import Testing

@testable import KiwiDeskCore

/// A Mac updated while it follows a sync folder (#4611): the boot's
/// own steps run over files the last release wrote, and only what
/// the user changed counts as this Mac's change.
@Suite("An update is no change to a followed folder", .serialized)
@MainActor
struct SyncAfterUpdateTests {
    /// What 6.4.0 wrote.
    private static let guiFormat = 32
    private static let profileFormat = 52

    private static let work = "profiles/Work.json"
    private static let spare = "profiles/Spare.json"

    private struct Desk {
        let core: KiwiCore
        let folder: URL
        @MainActor var config: URL { core.configDirectory }
    }

    private func temporary(_ name: String) -> URL {
        testTemporaryDirectory.appendingPathComponent(
            "kiwi-sync-update-\(name)-\(UUID().uuidString)"
        )
    }

    /// `value` as the last release stored it: today's encoding under
    /// that release's format, so the real migration runs over it.
    private func stored(_ value: some Encodable, format: Int) throws -> Data {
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

    private func profile(_ name: String) -> Profile {
        Profile(
            id: ProfileID(raw: "id-\(name)"),
            name: name,
            monitorSets: [MonitorSet(monitors: ["\(name):100x100"])],
            spaceModes: [:],
            settings: TilingSettings(),
            savedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }

    private func setup(_ floatRules: [String] = []) throws -> [String: Data] {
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

    private func write(_ files: [String: Data], in root: URL) throws {
        for (path, data) in files {
            let url = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: url)
        }
    }

    private func read(_ path: String, in root: URL) -> Data? {
        try? Data(contentsOf: root.appendingPathComponent(path))
    }

    /// A Mac that holds `files`, in step with a folder that does.
    private func inStep(_ files: [String: Data]) throws -> Desk {
        let folder = temporary("folder")
        let config = temporary("config")
        try write(files, in: folder)
        try write(files, in: config)
        let core = core(on: config, following: folder)
        let desk = Desk(core: core, folder: folder)
        desk.core.agree(on: SyncScan.hashes(in: folder), with: folder)
        return desk
    }

    private func core(on config: URL, following folder: URL) -> KiwiCore {
        let core = makeTestCore(configDirectory: config)
        core.onLog = { _ in }
        core.sync.chosenFolder = { folder }
        core.sync.followedFolder = { folder }
        // A setup offered nothing yet: each boot tops it up.
        core.desktopMemory.readLegacyShortcutOffer = { nil }
        return core
    }

    /// The boot's steps over the synced files, in its order.
    private func boot(_ core: KiwiCore) {
        core.loadConfigCarryingSync()
        core.topUpAndFollowSync()
    }

    private func floatRules(_ desk: Desk) -> [String]? {
        desk.core.guiConfigStore.load()?.floatRules
    }

    private func carried(_ desk: Desk) -> [String: String]? {
        SyncLedger.load(
            from: desk.core.url(of: .syncLedger),
            for: desk.folder
        )?.carried
    }

    /// What the other Mac put into the folder after its own update.
    private func otherMacWrites(_ rules: [String], _ desk: Desk) throws {
        var config = GuiConfig()
        config.floatRules = rules
        let encoder = JSONEncoder()
        try encoder.encode(config).write(
            to: desk.folder.appendingPathComponent("gui.json")
        )
    }

    @Test("The boot does rewrite the files the last release wrote")
    func bootRewrites() throws {
        let files = try setup()
        let desk = try inStep(files)
        desk.core.loadConfigCarryingSync()
        for path in ["gui.json", Self.work, Self.spare] {
            #expect(read(path, in: desk.config) != files[path])
        }
    }

    @Test("The folder's change comes in, its deletion too")
    func folderChangeComesIn() throws {
        let desk = try inStep(setup())
        try otherMacWrites(["app:Theirs"], desk)
        try FileManager.default.removeItem(
            at: desk.folder.appendingPathComponent(Self.spare)
        )
        boot(desk.core)
        #expect(desk.core.sync.status == .upToDate)
        #expect(floatRules(desk) == ["app:Theirs"])
        #expect(read(Self.spare, in: desk.config) == nil)
        #expect(carried(desk) == nil)
    }

    @Test("An unchanged folder takes the new format")
    func firstMacPushes() throws {
        let desk = try inStep(setup())
        boot(desk.core)
        #expect(desk.core.sync.status == .upToDate)
        #expect(
            SyncScan.hashes(in: desk.folder)
                == SyncScan.hashes(in: desk.config)
        )
        #expect(carried(desk) == nil)
    }

    @Test("An edit from before the update stays a conflict")
    func earlierEditStays() throws {
        let desk = try inStep(setup())
        let mine = try #require(setup(["app:Mine"])["gui.json"])
        try write(["gui.json": mine], in: desk.config)
        try otherMacWrites(["app:Theirs"], desk)
        boot(desk.core)
        #expect(desk.core.sync.status == .changedOnBoth)
        #expect(floatRules(desk) == ["app:Mine"])
    }

    @Test("An edit during the boot, or after it, stays a conflict")
    func laterEditStays() throws {
        for duringBoot in [true, false] {
            let desk = try inStep(setup())
            try otherMacWrites(["app:Theirs"], desk)
            desk.core.loadConfigCarryingSync()
            if !duringBoot {
                desk.core.sync.followedFolder = { nil }
                desk.core.topUpAndFollowSync()
            }
            var mine = try #require(desk.core.guiConfigStore.load())
            mine.floatRules = ["app:Mine"]
            try desk.core.guiConfigStore.save(mine)
            desk.core.sync.followedFolder = { desk.folder }
            if duringBoot {
                desk.core.topUpAndFollowSync()
            } else {
                desk.core.followSyncFolder(desk.folder)
            }
            #expect(desk.core.sync.status == .changedOnBoth)
            #expect(floatRules(desk) == ["app:Mine"])
        }
    }

    /// The scan ends by publishing the displays, and the profile that
    /// applies then may write this Mac's Space list into `gui.json`.
    @Test("A rewrite between the scan and the tail is carried")
    func scanTailIsCarried() throws {
        let desk = try inStep(setup())
        try otherMacWrites(["app:Theirs"], desk)
        desk.core.loadConfigCarryingSync()
        desk.core.boot.publish(.scanning(scanned: 1, total: 1))
        desk.core.handle(.displaysChanged([]))
        var config = try #require(desk.core.guiConfigStore.load())
        config.spaces = [SpaceID("only-here")]
        try desk.core.guiConfigStore.save(config)
        desk.core.topUpAndFollowSync()
        #expect(desk.core.sync.status == .upToDate)
        #expect(floatRules(desk) == ["app:Theirs"])
    }

    /// The first pass after the update finds the folder out of reach;
    /// the change waits there for the next launch.
    @Test("A rewrite is still known after a relaunch")
    func survivesARelaunch() throws {
        let desk = try inStep(setup())
        let aside = temporary("aside")
        try FileManager.default.moveItem(at: desk.folder, to: aside)
        boot(desk.core)
        #expect(desk.core.sync.status == .folderUnavailable)
        #expect(carried(desk)?["gui.json"] != nil)
        try FileManager.default.moveItem(at: aside, to: desk.folder)
        try otherMacWrites(["app:Theirs"], desk)
        let next = Desk(
            core: core(on: desk.config, following: desk.folder),
            folder: desk.folder
        )
        boot(next.core)
        #expect(next.core.sync.status == .upToDate)
        #expect(floatRules(next) == ["app:Theirs"])
    }

    @Test("A copy that fails keeps the rewrite known")
    func failedCopyKeepsIt() throws {
        let desk = try inStep(setup())
        try otherMacWrites(["app:Theirs"], desk)
        desk.core.loadConfigCarryingSync()
        // The config folder takes no new file, so the copy in fails.
        let files = FileManager.default
        func allow(_ mode: Int) {
            try? files.setAttributes(
                [.posixPermissions: mode],
                ofItemAtPath: desk.config.path
            )
        }
        allow(0o555)
        desk.core.followSyncFolder(desk.folder)
        allow(0o755)
        #expect(floatRules(desk) == [])
        #expect(carried(desk)?.keys.sorted() == ["gui.json"])
        desk.core.runSyncPass()
        #expect(desk.core.sync.status == .upToDate)
        #expect(floatRules(desk) == ["app:Theirs"])
        #expect(carried(desk) == nil)
    }

    /// Settings opens before management starts and reads every file.
    @Test("An update read before the start is known, an edit there not")
    func beforeTheStart() throws {
        for edits in [false, true] {
            let desk = try inStep(setup())
            try otherMacWrites(["app:Theirs"], desk)
            desk.core.carrySyncedFilesBeforeStart()
            if edits {
                var mine = try #require(desk.core.guiConfigStore.load())
                mine.floatRules = ["app:Mine"]
                try desk.core.guiConfigStore.save(mine)
            }
            boot(desk.core)
            #expect(
                desk.core.sync.status == (edits ? .changedOnBoth : .upToDate)
            )
            #expect(floatRules(desk) == [edits ? "app:Mine" : "app:Theirs"])
        }
    }

    /// A Lua-owned setup takes no top-up, and its load needs neither
    /// the profiles nor the libraries (#4611's open point).
    @Test("Every synced store is in this build's format after the load")
    func everyStoreIsRead() throws {
        var files = try setup()
        files["init.lua"] = Data(#"gesture.unbind("tap3", "")"#.utf8)
        files["looks.json"] = try stored(
            LookDocument(looks: []),
            format: LookDocument.currentFormat - 1
        )
        files["palettes.json"] = try stored(
            PaletteDocument(palettes: []),
            format: PaletteDocument.currentFormat - 1
        )
        let desk = try inStep(files)
        #expect(!desk.core.isGuiManaged)
        desk.core.loadConfigCarryingSync()
        let paths = files.keys.filter { $0 != "init.lua" }.sorted()
        for path in paths {
            let data = try #require(read(path, in: desk.config))
            #expect(ConfigMigration.migrated(data) == nil, "\(path)")
        }
        #expect(carried(desk)?.keys.sorted() == paths)
    }

    /// Nothing in the update may read this Mac. What does — the
    /// legacy shortcut offer, the Desktop count behind the Desktop
    /// rows, the live Space list — differs per Mac, and the second
    /// half holds that such a difference is no conflict either.
    @Test("Two Macs that changed nothing end alike")
    func twoMacsAgree() throws {
        let files = try setup()
        let one = try inStep(files)
        let two = try inStep(files)
        boot(one.core)
        boot(two.core)
        #expect(
            SyncScan.hashes(in: one.config) == SyncScan.hashes(in: two.config)
        )
        // A Mac whose own facts move its rewrite, updated second.
        let other = try inStep(files)
        other.core.desktopMemory.readLegacyShortcutOffer = {
            ShortcutOffer(desktop: 7, generation: 3)
        }
        for path in files.keys {
            let theirs = try #require(read(path, in: one.folder))
            try write([path: theirs], in: other.folder)
        }
        boot(other.core)
        #expect(other.core.sync.status == .upToDate)
        #expect(
            SyncScan.hashes(in: other.config)
                == SyncScan.hashes(in: one.config)
        )
    }
}
