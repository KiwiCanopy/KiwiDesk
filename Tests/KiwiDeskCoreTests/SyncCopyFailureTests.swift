import Foundation
import Testing

@testable import KiwiDeskCore

/// A copy that fails halfway leaves one side short of files (#4467).
/// The next pass must not take them for deleted and delete them on
/// the complete side.
@Suite("A failed copy costs the other side nothing (#4467)", .serialized)
@MainActor
struct SyncCopyFailureTests {
    private let files = FileManager.default

    /// A core and a followed folder that agree, `Work` in both.
    private func synced() throws -> (core: KiwiCore, folder: URL) {
        let core = makeTestCore()
        core.onLog = { _ in }
        try core.guiConfigStore.save(GuiConfig())
        try core.profiles.write(
            Profile(
                name: "Work",
                monitorSets: [MonitorSet(monitors: ["A:100x100"])],
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        try Data("-- both\n".utf8).write(to: core.configURL)
        let folder = testTemporaryDirectory.appendingPathComponent(
            "kiwi-sync-fail-\(UUID().uuidString)"
        )
        try files.createDirectory(
            at: folder,
            withIntermediateDirectories: true
        )
        core.followSyncFolder(folder)
        try #require(core.sync.status == .upToDate)
        try #require(holdsWork(folder) && holdsWork(core.configDirectory))
        core.sync.chosenFolder = { folder }
        return (core, folder)
    }

    private func holdsWork(_ root: URL) -> Bool {
        files.fileExists(
            atPath: root.appendingPathComponent("profiles/Work.json").path
        )
    }

    private func permit(_ mode: Int, _ url: URL) throws {
        try files.setAttributes(
            [.posixPermissions: mode],
            ofItemAtPath: url.path
        )
    }

    /// Runs `verb` with `root` closed to writes from the moment
    /// `last` went to the Trash, then opens it and runs a pass.
    private func fail(
        _ verb: String,
        _ core: KiwiCore,
        closing root: URL,
        after last: String
    ) throws {
        core.sync.trash = { url in
            try FileManager.default.removeItem(at: url)
            if url.lastPathComponent == last { try permit(0o555, root) }
        }
        let reply = core.execute(verb)
        try permit(0o755, root)
        #expect(reply.error?.contains("could not write") == true)
        try #require(!holdsWork(root))
        core.sync.trash = { try FileManager.default.removeItem(at: $0) }
        core.runSyncPass()
    }

    private func ledgerStands(_ core: KiwiCore) -> Bool {
        files.fileExists(atPath: core.url(of: .syncLedger).path)
    }

    /// The folder's profiles are swapped, never removed first, so
    /// another Mac reads no deletion.
    @Test("This Mac's copy fails: neither side loses a file")
    func fromThisMac() throws {
        let (core, folder) = try synced()
        try #require(ledgerStands(core))
        var stoodAtTheFirstChange = true
        core.sync.trash = { url in
            if url.lastPathComponent == "gui.json" {
                stoodAtTheFirstChange = ledgerStands(core)
                // The profiles about to go in are gone.
                try FileManager.default.removeItem(
                    at: url.deletingLastPathComponent()
                        .appendingPathComponent("profiles")
                )
            }
            try FileManager.default.removeItem(at: url)
        }
        let reply = core.execute("sync_from_this_mac")
        #expect(reply.error?.contains("could not write profiles") == true)
        #expect(!stoodAtTheFirstChange)
        #expect(!ledgerStands(core))
        #expect(holdsWork(folder) && holdsWork(core.configDirectory))
    }

    @Test("A copy that cannot forget the agreement changes nothing")
    func agreementStays() throws {
        let (core, folder) = try synced()
        let machine = core.url(of: .syncLedger).deletingLastPathComponent()
        try permit(0o555, machine)
        defer { try? permit(0o755, machine) }
        var trashed = 0
        core.sync.trash = { _ in trashed += 1 }
        #expect(!core.execute("sync_from_this_mac").isSuccess)
        #expect(!core.execute("sync_from_folder").isSuccess)
        #expect(trashed == 0)
        #expect(holdsWork(folder) && holdsWork(core.configDirectory))
    }

    /// The sync app brings another Mac's newer file while this Mac
    /// takes the older one: the next pass takes it, never undoes it.
    @Test("A file that arrives during a take is not overwritten")
    func arrivesDuringTheTake() throws {
        let (core, folder) = try synced()
        let theirs = folder.appendingPathComponent("init.lua")
        core.sync.trash = { url in
            try FileManager.default.removeItem(at: url)
            if url.lastPathComponent == "init.lua" {
                try Data("-- newer\n".utf8).write(to: theirs)
            }
        }
        #expect(core.execute("sync_from_folder").isSuccess)
        core.sync.trash = { try FileManager.default.removeItem(at: $0) }
        core.runSyncPass()
        #expect(
            try String(contentsOf: theirs, encoding: .utf8) == "-- newer\n"
        )
    }

    /// A take that leaves something out must not have the next pass
    /// delete it in the folder.
    @Test("What a take leaves out stays in the folder")
    func leftOut() throws {
        let (core, folder) = try synced()
        let palettes = folder.appendingPathComponent("palettes.json")
        let refused = try #require(core.paletteLibrary.builtins().first)
        try JSONEncoder().encode(PaletteDocument(palettes: [refused]))
            .write(to: palettes)
        let before = try Data(contentsOf: palettes)
        let reply = core.execute("sync_from_folder")
        guard case .object(let fields)? = reply.data else {
            Issue.record("no reply: \(reply)")
            return
        }
        #expect(fields["refused_palettes"] == .number(1))
        #expect(!ledgerStands(core))
        core.runSyncPass()
        #expect(try Data(contentsOf: palettes) == before)
    }

    /// Another Mac's picture can arrive before the look naming it.
    @Test("A picture no look names yet stays in the folder and comes in")
    func unnamedPicture() throws {
        let (core, folder) = try synced()
        let name = String(repeating: "a", count: 64) + ".png"
        let pictures = folder.appendingPathComponent("wallpapers")
        try files.createDirectory(
            at: pictures,
            withIntermediateDirectories: true
        )
        let picture = pictures.appendingPathComponent(name)
        try Data("picture".utf8).write(to: picture)
        #expect(core.execute("sync_from_folder").isSuccess)
        core.runSyncPass()
        #expect(files.fileExists(atPath: picture.path))
        #expect(
            files.fileExists(
                atPath: core.configDirectory
                    .appendingPathComponent("wallpapers/\(name)").path
            )
        )
    }

    @Test("A stage a crash left goes to the Trash")
    func staleStage() throws {
        let (core, folder) = try synced()
        let stage = folder.appendingPathComponent(
            KiwiCore.incomingPrefix + "old"
        )
        try files.createDirectory(
            at: stage,
            withIntermediateDirectories: true
        )
        try Data("old".utf8).write(
            to: stage.appendingPathComponent("looks.json")
        )
        var trashed: [String] = []
        core.sync.trash = { url in
            trashed.append(url.lastPathComponent)
            try FileManager.default.removeItem(at: url)
        }
        #expect(core.execute("sync_from_this_mac").isSuccess)
        #expect(trashed.contains("looks.json"))
        #expect(!files.fileExists(atPath: stage.path))
    }

    @Test("A reset forgets the agreement first, or changes nothing")
    func resetForgetsFirst() throws {
        let (core, _) = try synced()
        let machine = core.url(of: .syncLedger).deletingLastPathComponent()
        try permit(0o555, machine)
        let refused = core.resetAllSettings(trash: { _ in })
        try permit(0o755, machine)
        #expect(!refused)
        #expect(holdsWork(core.configDirectory))
        var stood = true
        core.resetAllSettings(trash: { url in
            if url.lastPathComponent == "gui.json" {
                stood = ledgerStands(core)
            }
            try FileManager.default.removeItem(at: url)
        })
        #expect(!stood)
    }

    @Test("The folder's copy fails: the folder keeps its files")
    func fromFolder() throws {
        let (core, folder) = try synced()
        try fail(
            "sync_from_folder",
            core,
            closing: core.configDirectory,
            after: "init.lua"
        )
        #expect(holdsWork(folder))
        #expect(core.sync.status == .changedOnBoth)
    }

    @Test("A folder without init.lua says this Mac's went")
    func initLuaRemoved() throws {
        let (core, folder) = try synced()
        try files.removeItem(at: folder.appendingPathComponent("init.lua"))
        let reply = core.execute("sync_from_folder")
        guard case .object(let fields)? = reply.data else {
            Issue.record("no reply: \(reply)")
            return
        }
        #expect(fields["init_lua"] == .string("removed"))
    }
}
