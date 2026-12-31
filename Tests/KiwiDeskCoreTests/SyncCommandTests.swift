import Foundation
import Testing

@testable import KiwiDeskCore

/// Sync across Macs from the command line (#4370) through the real
/// dispatch, over two scratch folders and choices held in memory.
@Suite("Sync verbs (#4370)", .serialized)
@MainActor
struct SyncCommandTests {
    /// What the app's defaults would hold.
    private final class Choices {
        var folder: URL?
        var follows = true
    }

    private struct Desk {
        let core: KiwiCore
        let folder: URL
        let choices: Choices
    }

    private func desk() throws -> Desk {
        let core = makeTestCore()
        core.onLog = { _ in }
        try core.guiConfigStore.save(GuiConfig())
        let folder = testTemporaryDirectory.appendingPathComponent(
            "kiwi-sync-verb-\(UUID().uuidString)",
            isDirectory: true
        )
        try FileManager.default.createDirectory(
            at: folder,
            withIntermediateDirectories: true
        )
        let choices = Choices()
        core.sync.storeFolder = { choices.folder = $0 }
        core.sync.storeFollows = { choices.follows = $0 }
        core.sync.chosenFolder = { choices.folder }
        core.sync.followedFolder = {
            choices.follows ? choices.folder : nil
        }
        return Desk(core: core, folder: folder, choices: choices)
    }

    private func write(_ text: String, _ name: String, in root: URL) throws {
        try Data(text.utf8).write(to: root.appendingPathComponent(name))
    }

    private func has(_ name: String, in root: URL) -> Bool {
        FileManager.default.fileExists(
            atPath: root.appendingPathComponent(name).path
        )
    }

    private func fields(_ reply: CommandResponse) -> [String: JSONValue] {
        guard case .object(let object)? = reply.data else { return [:] }
        return object
    }

    @Test("Choosing a folder follows it and copies at once")
    func chooseFollows() throws {
        let desk = try desk()
        desk.choices.follows = false
        var told = 0
        desk.core.settingsLink.onSyncChoiceChanged = { told += 1 }
        let reply = desk.core.execute(
            "set_sync_folder",
            args: [.string(desk.folder.path)]
        )
        #expect(
            fields(reply) == [
                "folder": .string(desk.folder.path),
                "following": .bool(true),
                "status": .string("up_to_date"),
            ]
        )
        #expect(has("gui.json", in: desk.folder))
        #expect(told == 1)
        let cleared = desk.core.execute(
            "set_sync_folder",
            args: [.string("")]
        )
        #expect(
            fields(cleared) == [
                "folder": .null, "following": .bool(false),
                "status": .string("off"),
            ]
        )
        #expect(desk.choices.folder == nil && desk.core.sync.folder == nil)
        #expect(has("gui.json", in: desk.folder))
        #expect(told == 2)
    }

    @Test("A folder that cannot be synced is refused and not stored")
    func badFolderIsNotStored() throws {
        let desk = try desk()
        let config = desk.core.configDirectory.path
        for args in [
            [], [.string("Sync")], [.string(config)],
            [.string(desk.folder.path + "/gone")],
        ] as [[JSONValue]] {
            #expect(
                !desk.core.execute("set_sync_folder", args: args).isSuccess
            )
        }
        #expect(desk.choices.folder == nil && desk.core.sync.folder == nil)
    }

    @Test("Following turns off and on, and on needs a folder")
    func following() throws {
        let desk = try desk()
        let on: [JSONValue] = [.bool(true)]
        #expect(
            !desk.core.execute("set_sync_following", args: on).isSuccess
        )
        desk.core.chooseSyncFolder(desk.folder)
        var told = 0
        desk.core.settingsLink.onSyncChoiceChanged = { told += 1 }
        let off = desk.core.execute(
            "set_sync_following",
            args: [.bool(false)]
        )
        #expect(fields(off)["following"] == .bool(false))
        #expect(
            fields(off)["folder"] == .string(desk.folder.path)
        )
        #expect(desk.core.sync.folder == nil && told == 1)
        desk.core.appVerbs.onTestDesk = true
        for (verb, args) in [
            ("set_sync_following", on), ("sync_from_this_mac", []),
            ("set_sync_folder", [.string(desk.folder.path)]),
        ] {
            let reply = desk.core.execute(verb, args: args)
            #expect(
                reply.error?.contains(TestDesk.variable) == true,
                "\(verb)"
            )
        }
        #expect(!desk.choices.follows)
        desk.core.appVerbs.onTestDesk = false
        #expect(
            fields(desk.core.execute("set_sync_following", args: on))[
                "following"
            ] == .bool(true)
        )
        #expect(desk.core.sync.folder != nil && told == 2)
    }

    /// The choices keep a draft, which following does; a copy of
    /// whole files would leave its edits out or drop them.
    @Test("Both copies refuse beside an unsaved draft, no choice does")
    func draftRefusesTheCopies() throws {
        let desk = try desk()
        desk.core.settingsLink.isDraftDirty = { true }
        #expect(
            desk.core.execute(
                "set_sync_folder",
                args: [.string(desk.folder.path)]
            ).isSuccess
        )
        #expect(
            desk.core.execute("set_sync_following", args: [.bool(false)])
                .isSuccess
        )
        try write("-- here\n", "init.lua", in: desk.core.configDirectory)
        try write("-- there\n", "init.lua", in: desk.folder)
        for verb in ["sync_from_this_mac", "sync_from_folder"] {
            #expect(
                desk.core.execute(verb).error == KiwiCore.unsavedDraft
            )
        }
        for (root, text) in [
            (desk.core.configDirectory, "-- here\n"),
            (desk.folder, "-- there\n"),
        ] {
            #expect(
                try String(
                    contentsOf: root.appendingPathComponent("init.lua"),
                    encoding: .utf8
                ) == text
            )
        }
    }

    @Test("Neither copy runs without a chosen folder")
    func copiesNeedAFolder() throws {
        let desk = try desk()
        for verb in ["sync_from_this_mac", "sync_from_folder"] {
            let reply = desk.core.execute(verb)
            #expect(reply.error?.contains("set_sync_folder") == true)
        }
    }

    /// Both sides changed, so following stands still until a side is
    /// picked; the reply already carries the settled status.
    @Test("This Mac's configuration replaces the folder's")
    func fromThisMac() throws {
        let desk = try desk()
        try write("-- here\n", "init.lua", in: desk.core.configDirectory)
        try write("-- there\n", "init.lua", in: desk.folder)
        let chosen = desk.core.execute(
            "set_sync_folder",
            args: [.string(desk.folder.path)]
        )
        #expect(fields(chosen)["status"] == .string("changed_on_both"))
        var trashed: [String] = []
        desk.core.sync.trash = {
            trashed.append($0.lastPathComponent)
            try FileManager.default.removeItem(at: $0)
        }
        let reply = desk.core.execute("sync_from_this_mac")
        #expect(fields(reply)["status"] == .string("up_to_date"))
        #expect(trashed.contains("init.lua"))
        #expect(
            try String(
                contentsOf: desk.folder.appendingPathComponent("init.lua"),
                encoding: .utf8
            ) == "-- here\n"
        )
    }

    @Test("The folder's configuration replaces this Mac's")
    func fromFolder() throws {
        let desk = try desk()
        desk.core.chooseSyncFolder(desk.folder)
        desk.core.setSyncFollowing(false)
        try write("-- there\n", "init.lua", in: desk.folder)
        var reloads = 0
        desk.core.onSetupReplaced = { reloads += 1 }
        let reply = desk.core.execute("sync_from_folder")
        #expect(reply.isSuccess)
        #expect(
            Set(fields(reply).keys) == [
                "init_lua", "skipped_profiles", "refused_palettes",
                "refused_looks",
            ]
        )
        #expect(reloads == 1)
        #expect(
            try String(contentsOf: desk.core.configURL, encoding: .utf8)
                == "-- there\n"
        )
    }

    /// An empty folder refuses before a file here is touched, so an
    /// open Settings has nothing to re-read.
    @Test("A refused copy leaves this Mac and Settings alone")
    func refusedCopy() throws {
        let desk = try desk()
        desk.choices.folder = desk.folder
        var reloads = 0
        desk.core.onSetupReplaced = { reloads += 1 }
        #expect(!desk.core.execute("sync_from_folder").isSuccess)
        #expect(reloads == 0)
        #expect(has("gui.json", in: desk.core.configDirectory))
    }

    /// A read of the folder would find it gone.
    @Test("The status reads no folder")
    func statusReadsStoredState() throws {
        let desk = try desk()
        desk.core.chooseSyncFolder(desk.folder)
        try FileManager.default.removeItem(at: desk.folder)
        #expect(
            fields(desk.core.execute("get_sync_status"))
                == [
                    "folder": .string(desk.folder.path),
                    "following": .bool(true),
                    "status": .string("up_to_date"),
                ]
        )
    }

    /// The row chooses it too: the pass runs once the files arrive.
    @Test("A folder still downloading is chosen and waits")
    func stillDownloading() throws {
        let desk = try desk()
        try write("", ".gui.json.icloud", in: desk.folder)
        let reply = desk.core.execute(
            "set_sync_folder",
            args: [.string(desk.folder.path)]
        )
        #expect(fields(reply)["status"] == .string("folder_unavailable"))
        #expect(desk.choices.folder != nil)
        #expect(!has("gui.json", in: desk.folder))
        let copy = desk.core.execute("sync_from_folder")
        #expect(copy.error?.contains("not on this Mac yet") == true)
    }

    /// A placeholder left behind reads well and never downloads, so
    /// each pass waits longer than the one before.
    @Test("A file that never arrives is tried again, ever later")
    func retriesLater() async throws {
        let desk = try desk()
        desk.core.sync.quietDelay = 0.01
        try write("", ".gui.json.icloud", in: desk.folder)
        desk.core.execute(
            "set_sync_folder",
            args: [.string(desk.folder.path)]
        )
        desk.core.execute("set_sync_following", args: [.bool(true)])
        #expect(await pollUntil { desk.core.sync.fetchRounds >= 3 })
        // The file came: nothing is owed any more.
        try FileManager.default.removeItem(
            at: desk.folder.appendingPathComponent(".gui.json.icloud")
        )
        desk.core.runSyncPass()
        #expect(desk.core.sync.retry == nil)
        #expect(desk.core.sync.fetchRounds == 0)
        #expect(KiwiCore.fetchRetryDelay(after: 0, quiet: 1) == 1)
        #expect(KiwiCore.fetchRetryDelay(after: 3, quiet: 1) == 8)
        #expect(KiwiCore.fetchRetryDelay(after: 50, quiet: 1) == 256)
    }
}
