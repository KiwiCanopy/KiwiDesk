import Foundation
import Testing

@testable import KiwiDeskCore

/// A Mac updated while it follows a sync folder (#4611): the boot's
/// own steps run over files the last release wrote, and only what
/// the user changed counts as this Mac's change.
@Suite("An update is no change to a followed folder", .serialized)
@MainActor
struct SyncAfterUpdateTests: SyncUpdateSuite {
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
        let next = SyncUpdateDesk(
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
}
