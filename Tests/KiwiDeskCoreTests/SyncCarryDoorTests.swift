import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The doors KiwiDesk's own rewrites of a followed setup go through,
/// beside the boot's load and tail (`SyncAfterUpdateTests`, #4611).
@Suite("Every rewrite of KiwiDesk's own is carried", .serialized)
@MainActor
struct SyncCarryDoorTests: SyncUpdateSuite {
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
        for artifact in ConfigArtifact.allCases
        where artifact.syncs && artifact != .wallpapers {
            let name = SyncFolder.name(of: artifact)
            #expect(files.keys.contains { $0.hasPrefix(name) })
        }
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

    /// A screen report in the middle of the scan applies the count's
    /// default, which stores this Mac's screens in its profile; the
    /// scan's own end reports the screens again.
    @Test(
        "A rewrite by a screen report is carried, an edit after it not",
        arguments: [false, true]
    )
    func screenReportIsCarried(edits: Bool) throws {
        let desk = try inStep(setup())
        desk.core.loadConfigCarryingSync()
        try desk.core.profiles.setDefault(name: "Work", count: 1)
        var theirs = profile("Work")
        theirs.savedAt = Date(timeIntervalSince1970: 1_800_000_000)
        try write(
            [Self.work: stored(theirs, format: Profile.currentFormat)],
            in: desk.folder
        )
        let loaded = read(Self.work, in: desk.config)
        let screen = Display(
            id: DisplayID(1),
            name: "A",
            frame: CGRect(x: 0, y: 0, width: 100, height: 100)
        )
        desk.core.boot.publish(.scanning(scanned: 1, total: 2))
        desk.core.handle(.displaysChanged([screen]))
        #expect(read(Self.work, in: desk.config) != loaded)
        if edits {
            var mine = try desk.core.profiles.read(name: "Work")
            mine.savedAt = Date(timeIntervalSince1970: 1_900_000_000)
            try desk.core.profiles.write(mine)
        }
        desk.core.handle(.displaysChanged([screen]))
        desk.core.topUpAndFollowSync()
        #expect(
            desk.core.sync.status == (edits ? .changedOnBoth : .upToDate)
        )
        let kept = try desk.core.profiles.read(name: "Work").savedAt
        #expect((kept == theirs.savedAt) == !edits)
    }

    @Test("Past the boot a rewrite is this Mac's change")
    func laterRewriteIsNotCarried() throws {
        let desk = try inStep(setup())
        desk.core.boot.publish(.ready)
        desk.core.carryingSyncAtBoot { _ = desk.core.profiles.scan() }
        #expect(carried(desk) == nil)
    }

    /// The other Mac still runs the last release, and writes again
    /// before this Mac's rewrite of its file went out.
    @Test("An older file that came in is carried as it is rewritten")
    func olderFileComesIn() throws {
        let desk = try inStep(setup())
        boot(desk.core)
        let old = try setup(["app:Theirs"])
        try write(["gui.json": #require(old["gui.json"])], in: desk.folder)
        desk.core.runSyncPass()
        #expect(floatRules(desk) == ["app:Theirs"])
        #expect(carried(desk)?["gui.json"] != nil)
        try otherMacWrites(["app:Later"], desk)
        desk.core.runSyncPass()
        #expect(desk.core.sync.status == .upToDate)
        #expect(floatRules(desk) == ["app:Later"])
    }
}
