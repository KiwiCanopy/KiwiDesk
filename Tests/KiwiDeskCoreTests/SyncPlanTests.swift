import Foundation
import Testing

@testable import KiwiDeskCore

/// The pass's decision (#2324 slice 3), over hash maps alone: a
/// file one side changed goes to the other, a file both changed
/// stops the pass, and with no agreement only equal sides or an
/// empty folder settle.
@Suite("A sync pass copies what one side changed")
struct SyncPlanTests {
    private func ledger(
        _ agreed: [String: String],
        carried: [String: String]? = nil
    ) -> SyncLedger {
        SyncLedger(folder: "/f", agreed: agreed, carried: carried)
    }

    @Test("A change here goes out; a change there comes in")
    func oneSidedChangesCross() {
        let plan = SyncPlan.plan(
            here: ["gui.json": "b", "looks.json": "l"],
            folder: ["gui.json": "a", "looks.json": "m"],
            ledger: ledger(["gui.json": "a", "looks.json": "l"])
        )
        #expect(plan.push == ["gui.json"])
        #expect(plan.pull == ["looks.json"])
        #expect(plan.diverged.isEmpty)
    }

    @Test("A deletion on one side removes the file on the other")
    func deletionsCross() {
        let plan = SyncPlan.plan(
            here: ["profiles/A.json": "a"],
            folder: ["profiles/B.json": "b"],
            ledger: ledger(["profiles/A.json": "a", "profiles/B.json": "b"])
        )
        #expect(plan.removeFromFolder == ["profiles/B.json"])
        #expect(plan.removeHere == ["profiles/A.json"])
    }

    @Test("Equal sides copy nothing, whatever the agreement says")
    func equalSidesAreQuiet() {
        let plan = SyncPlan.plan(
            here: ["gui.json": "x"],
            folder: ["gui.json": "x"],
            ledger: ledger(["gui.json": "old"])
        )
        #expect(plan == SyncPlan())
    }

    @Test("A file both sides changed stops the whole pass")
    func bothChangedDiverges() {
        let plan = SyncPlan.plan(
            here: ["gui.json": "b", "looks.json": "n"],
            folder: ["gui.json": "c", "looks.json": "l"],
            ledger: ledger(["gui.json": "a", "looks.json": "l"])
        )
        #expect(plan.diverged == ["gui.json"])
        #expect(plan.copiesNothing)
    }

    @Test("With no agreement, an empty folder takes this Mac's")
    func noAgreementEmptyFolderPushes() {
        let plan = SyncPlan.plan(
            here: ["gui.json": "a", "init.lua": "l"],
            folder: [:],
            ledger: nil
        )
        #expect(plan.push == ["gui.json", "init.lua"])
    }

    @Test("With no agreement, differing sides diverge")
    func noAgreementDiffersDiverges() {
        let plan = SyncPlan.plan(
            here: ["gui.json": "a"],
            folder: ["gui.json": "b"],
            ledger: nil
        )
        #expect(plan.diverged == ["gui.json"])
        #expect(plan.copiesNothing)
    }

    @Test("A file KiwiDesk rewrote here counts as unchanged (#4611)")
    func carriedFollowsTheFolder() {
        let plan = SyncPlan.plan(
            here: ["changed": "new", "dropped": "new", "same": "new"],
            folder: ["changed": "theirs", "same": "old"],
            ledger: ledger(
                ["changed": "old", "dropped": "old", "same": "old"],
                carried: ["changed": "new", "dropped": "new", "same": "new"]
            )
        )
        #expect(plan.pull == ["changed"])
        #expect(plan.removeHere == ["dropped"])
        #expect(plan.push == ["same"])
        #expect(plan.diverged.isEmpty)
    }

    @Test("A file changed or deleted after the rewrite still diverges")
    func editAfterTheRewriteDiverges() {
        let plan = SyncPlan.plan(
            here: ["edited": "mine"],
            folder: ["edited": "theirs", "deleted": "theirs"],
            ledger: ledger(
                ["edited": "old", "deleted": "old"],
                carried: ["edited": "new", "deleted": "new"]
            )
        )
        #expect(plan.diverged == ["deleted", "edited"])
        #expect(plan.copiesNothing)
    }
}

/// Which names a folder pass reads (#2324 slice 3): the setup's,
/// never a conflict copy, a placeholder or a temporary.
@Suite("A sync pass reads only the setup's names")
struct SyncScanTests {
    private func folder(_ files: [String]) throws -> URL {
        let root =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-sync-scan-\(UUID().uuidString)")
        for file in files {
            let url = root.appendingPathComponent(file)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data(file.utf8).write(to: url)
        }
        return root
    }

    /// A look picture's library name (#3478).
    static let picture = String(repeating: "c", count: 64) + ".png"

    @Test("Setup files and profiles are synced; the rest is not")
    func syncedPaths() throws {
        let root = try folder([
            "gui.json", "init.lua", "palettes.json", "looks.json",
            "profiles/Work.json", "profiles/~Work.json", "sync.json",
            "notes.txt",
            "gui 2.json", ".gui.json.icloud", "profiles/.DS_Store",
            "profiles/Work (conflicted copy 2026-10-19).json",
            ".kiwidesk-incoming-1", "machine.json",
            "wallpapers/\(Self.picture)", "wallpapers/photo 2.png",
        ])
        #expect(
            SyncScan.syncedPaths(in: root) == [
                "gui.json", "init.lua", "looks.json", "palettes.json",
                "profiles/Work.json", "wallpapers/\(Self.picture)",
            ]
        )
        #expect(Set((SyncScan.hashes(in: root) ?? [:]).keys).count == 6)
    }

    @Test("Each sync app's conflict copy is reported")
    func conflictCopies() throws {
        let root = try folder([
            "gui.json", "gui 2.json", "init 3.lua",
            "looks.sync-conflict-20261019-120000-ABCDEFG.json",
            "palettes (Mac's conflicted copy).json", "guide.json",
            "profiles/Work.json", "profiles/Work 2.json",
            "profiles/Home.sync-conflict-1.json",
        ])
        #expect(
            SyncScan.conflictCopies(in: root) == [
                "gui 2.json", "init 3.lua",
                "looks.sync-conflict-20261019-120000-ABCDEFG.json",
                "palettes (Mac's conflicted copy).json",
                "profiles/Home.sync-conflict-1.json",
            ]
        )
    }

    @Test("iCloud's numbered twin of a profile is a conflict copy")
    func numberedProfileTwin() throws {
        let root = try folder([])
        let profiles = root.appendingPathComponent("profiles")
        try FileManager.default.createDirectory(
            at: profiles,
            withIntermediateDirectories: true
        )
        for (name, id) in [
            ("Work", "A"), ("Work 2", "A"), ("Home", "B"),
            ("Home 2", "C"),
        ] {
            try Data(#"{"id": "\#(id)"}"#.utf8).write(
                to: profiles.appendingPathComponent(name + ".json")
            )
        }
        #expect(SyncScan.conflictCopies(in: root) == ["profiles/Work 2.json"])
        #expect(
            SyncScan.syncedPaths(in: root) == [
                "profiles/Home 2.json", "profiles/Home.json",
                "profiles/Work.json",
            ]
        )
    }

    @Test("A file that cannot be read holds the whole scan")
    func unreadableHolds() throws {
        let root = try folder(["gui.json", "looks.json"])
        let looks = root.appendingPathComponent("looks.json")
        try FileManager.default.setAttributes(
            [.posixPermissions: 0],
            ofItemAtPath: looks.path
        )
        defer {
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o644],
                ofItemAtPath: looks.path
            )
        }
        #expect(SyncScan.hashes(in: root) == nil)
    }

    @Test("An iCloud placeholder is found, top level or in profiles")
    func placeholders() throws {
        let root = try folder([
            ".gui.json.icloud", "profiles/.Work.json.icloud",
            ".DS_Store",
        ])
        #expect(
            Set(SyncScan.placeholders(in: root).map(\.lastPathComponent))
                == [".gui.json.icloud", ".Work.json.icloud"]
        )
    }

    /// Every file a copy takes counts, whatever its name; one beside
    /// the setup does not (#4370).
    @Test("Every file a door reads is asked whether it is downloaded")
    func notDownloaded() throws {
        let root = try folder([
            "gui.json", "profiles/Work.json", "profiles/notes.txt",
            "wallpapers/old.png", "notes.txt", SyncFolder.stampName,
        ])
        var asked: [String] = []
        let missing = SyncScan.notDownloaded(in: root) {
            asked.append($0.lastPathComponent)
            return ["Work.json", "old.png"].contains($0.lastPathComponent)
        }
        #expect(
            Set(asked) == [
                root.lastPathComponent, "profiles", "wallpapers",
                "gui.json", "Work.json", "notes.txt", "old.png",
                SyncFolder.stampName,
            ]
        )
        #expect(asked.filter { $0 == "notes.txt" }.count == 1)
        #expect(
            missing.map(\.lastPathComponent) == ["Work.json", "old.png"]
        )
    }

    /// Listing a folder still in the cloud waits for it.
    @Test("A folder in the cloud is asked for before it is listed")
    func evictedFolder() throws {
        let root = try folder(["gui.json", "profiles/Work.json"])
        var asked: [String] = []
        let missing = SyncScan.notDownloaded(in: root) {
            asked.append($0.lastPathComponent)
            return $0.lastPathComponent == "profiles"
        }
        #expect(missing.map(\.lastPathComponent) == ["profiles"])
        #expect(!asked.contains("Work.json"))
        #expect(!asked.contains("gui.json"))
    }

    @Test("A placeholder counts in every folder of the setup")
    func placeholdersInEveryFolder() throws {
        let root = try folder([
            ".gui.json.icloud", "profiles/.Work.json.icloud",
            "wallpapers/.a.png.icloud",
        ])
        #expect(SyncScan.placeholders(in: root).count == 3)
    }

    /// Read as empty, its files would be deleted on the other side
    /// (#4467).
    @Test("A folder that cannot be listed gives no answer")
    func unlistable() throws {
        let root = try folder(["gui.json", "profiles/Work.json"])
        #expect(SyncScan.hashes(in: root)?.count == 2)
        let profiles = root.appendingPathComponent("profiles").path
        let files = FileManager.default
        try files.setAttributes([.posixPermissions: 0], ofItemAtPath: profiles)
        defer {
            try? files.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: profiles
            )
        }
        #expect(SyncScan.hashes(in: root) == nil)
    }

    /// An ejected volume or a renamed folder, not an empty one.
    @Test("A folder that is gone gives no answer")
    func gone() throws {
        let root = try folder(["gui.json"])
        try FileManager.default.removeItem(at: root)
        #expect(SyncScan.hashes(in: root) == nil)
    }
}
