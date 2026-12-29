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

    @Test("This Mac's copy fails: this Mac keeps its files")
    func fromThisMac() throws {
        let (core, folder) = try synced()
        try fail(
            "sync_from_this_mac",
            core,
            closing: folder,
            after: "profiles"
        )
        #expect(holdsWork(core.configDirectory))
        #expect(core.sync.status == .changedOnBoth)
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
