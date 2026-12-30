import Foundation
import Testing

@testable import KiwiDeskCore

/// `keep_settings` for the app-wide values (#4461 ▸ Ruling 4): the
/// named value alone reaches `gui.json`, with a profile loaded or not.
@Suite("Keep app-wide values (#4461)", .serialized)
@MainActor
struct KeepAppWideTests {
    private static let sound = "/app_wide/refusal/sound"
    private static let lenses = KeepPointer.string(KeepJudge.lensPath)

    private func kept(_ core: KiwiCore, _ ids: [String]) -> [String] {
        let answer = core.execute(
            KiwiCore.keepSettingsCommand,
            args: ids.map(JSONValue.string)
        )
        return (answer.data?.objectValue?["kept"]?.arrayValue ?? [])
            .compactMap { $0.objectValue?["id"]?.stringValue }
    }

    private func stored(_ core: KiwiCore) -> AppWideSettings? {
        core.guiConfigStore.load()?.appWide
    }

    /// The leaf the refusal-sound verb touches on `core`.
    private func soundLeaf(_ core: KiwiCore) throws -> TouchedLeaf {
        let report = KeepFixture.report(
            core,
            "set_refusal_sound",
            [.bool(!core.appWide.refusalSound)]
        )
        return try #require(KeepFixture.leaf(report, Self.sound))
    }

    @Test("one kept value leaves another unkept")
    func keepsTheNamedValueAlone() throws {
        let core = try KeepFixture.core()
        let before = core.appWide
        _ = try soundLeaf(core)
        _ = core.execute(
            "quit.set_grid_target_depth",
            args: [.number(Double(before.quitGridTargetDepth + 1))]
        )
        #expect(kept(core, [Self.sound]) == [Self.sound])
        #expect(stored(core)?.refusalSound == !before.refusalSound)
        #expect(
            stored(core)?.quitGridTargetDepth == before.quitGridTargetDepth
        )
        // Live keeps the unkept one until the next load drops it.
        #expect(
            core.appWide.quitGridTargetDepth == before.quitGridTargetDepth + 1
        )
        core.loadConfig()
        #expect(core.appWide.refusalSound == !before.refusalSound)
        #expect(core.appWide.quitGridTargetDepth == before.quitGridTargetDepth)
    }

    @Test("it needs no loaded profile")
    func keepsWithoutProfile() throws {
        let core = try KeepFixture.core()
        core.profiles.resetAdoption()
        try #require(core.profiles.currentName == nil)
        let leaf = try soundLeaf(core)
        #expect(leaf.owner == .appWide)
        #expect(kept(core, [leaf.id]) == [leaf.id])
        #expect(stored(core)?.refusalSound == core.appWide.refusalSound)
    }

    @Test("a group, or a leaf nothing holds, is unknown")
    func groupIsUnknown() throws {
        let core = try KeepFixture.core()
        for id in ["quit", "tiling", "kiwivision", "quit/nope"] {
            let path =
                [KeepRoot.appWide]
                + id.split(separator: "/").map(String.init)
            #expect(
                core.keepJudge(judging: [path]).verdict(of: path)?.notKeepable
                    == .unknown,
                "\(id)"
            )
        }
    }

    /// Off and an unset key are absent from their group.
    @Test(
        "a value set back to an absent default is stored, and kept",
        arguments: [
            (
                "kiwivision.set_maximize", ["full"], ["off"],
                "/app_wide/kiwivision/maximize"
            ),
            (
                "kiwihub.set_key", ["up", "ctrl+n"], ["up"],
                "/app_wide/kiwihub/key/up"
            ),
        ]
    )
    func absentDefault(
        verb: String,
        set: [String],
        reset: [String],
        id: String
    ) throws {
        let core = try KeepFixture.core()
        func run(_ args: [String]) throws -> TouchedLeaf {
            let report = KeepFixture.report(
                core,
                verb,
                args.map(JSONValue.string)
            )
            return try #require(KeepFixture.leaf(report, id))
        }
        // As a launch leaves it: the groups are in the file.
        let landed = core.setAppWide(persisting: true) { _ in }
        try #require(landed)
        _ = try run(set)
        let back = try run(reset)
        #expect(back.notKeepable == nil)
        #expect(back.stored)
        _ = try run(set)
        #expect(kept(core, [id]) == [id])
        #expect(try !run(reset).stored)
        // The sound beside it lands too: one bad leaf costs no other.
        _ = try soundLeaf(core)
        #expect(Set(kept(core, [id, Self.sound])) == [id, Self.sound])
        #expect(stored(core)?.groupsJSON == core.appWide.groupsJSON)
    }

    /// Runs `body` while `gui.json` cannot be written; the profiles
    /// folder still can.
    private func withoutWrites(
        _ core: KiwiCore,
        _ body: () throws -> Void
    ) throws {
        let path = core.configDirectory.path
        let manager = FileManager.default
        try manager.setAttributes(
            [.posixPermissions: 0o555],
            ofItemAtPath: path
        )
        defer {
            try? manager.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: path
            )
        }
        try body()
    }

    /// The ledger keeps a General row's value for the next write.
    /// The tiling toggle's are written by the rule door.
    @Test("a value whose write failed is not told as stored")
    func waitingWriteIsNotStored() throws {
        let core = try KeepFixture.core()
        let sound = !core.appWide.refusalSound
        try withoutWrites(core) {
            let landed = core.setAppWide(persisting: true) {
                $0.refusalSound = sound
            }
            #expect(!landed)
        }
        let path = try #require(KeepPointer.path(Self.sound))
        #expect(
            core.keepJudge(judging: [path]).verdict(of: path)?.stored == false
        )
        #expect(kept(core, [Self.sound]) == [Self.sound])
        #expect(stored(core)?.refusalSound == sound)
    }

    @Test("a keep lands a tiling base whose write failed")
    func waitingBaseIsKept() throws {
        let core = try KeepFixture.core()
        let first = core.setAppWide(persisting: true) { _ in }
        try #require(first)
        let on = !core.appWide.tilingStartGlobal
        try withoutWrites(core) {
            let landed = core.setAppWide(persisting: true) {
                $0.tilingStartGlobal = on
            }
            #expect(!landed)
        }
        let id = "/app_wide/tiling/start_global"
        #expect(kept(core, [id]) == [id])
        #expect(stored(core)?.tilingStartGlobal == on)
    }

    @Test("an owed crossing refuses it")
    func owedCrossingRefuses() throws {
        let core = try KeepFixture.core()
        core.appWideLedger.owed = ["Work": AppWideSettings()]
        let leaf = try soundLeaf(core)
        #expect(leaf.notKeepable == .notAdopted)
        #expect(kept(core, [leaf.id]).isEmpty)
        #expect(core.appWideLedger.owed != nil)
    }

    @Test("a gui.json a newer KiwiDesk wrote refuses it")
    func newerFileRefuses() throws {
        let core = try KeepFixture.core()
        let file = core.url(of: .guiConfig)
        var root = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: file))
                as? [String: Any]
        )
        root["format"] = GuiConfig.currentFormat + 1
        try JSONSerialization.data(withJSONObject: root).write(to: file)
        let bytes = try Data(contentsOf: file)
        let leaf = try soundLeaf(core)
        #expect(leaf.owner == .appWide)
        #expect(leaf.notKeepable == .newerFormat)
        #expect(kept(core, [leaf.id]).isEmpty)
        #expect(try Data(contentsOf: file) == bytes)
    }

    // MARK: - Lenses

    private func lens(_ core: KiwiCore, _ fields: [String: JSONValue]) {
        let table = fields.merging(["name": .string("Writing")]) { $1 }
        #expect(
            core.execute(
                "kiwivision.define_lens",
                args: [.object(table)]
            ).isSuccess
        )
    }

    /// Settings cannot draw a lens's fade, so `gui.json` never stores
    /// one (#3246).
    @Test("a lens with a fade refuses the list until it goes")
    func fadeRefusesTheList() throws {
        let core = try KeepFixture.core()
        lens(core, ["fade_duration": .number(400)])
        try #require(
            core.appWide.visionLenses.first?.overrides.fadeDuration == 400
        )
        let verdict = core.keepJudge(judging: [KeepJudge.lensPath])
            .verdict(of: KeepJudge.lensPath)
        #expect(verdict?.notKeepable == .lensFade)
        #expect(kept(core, [Self.lenses]).isEmpty)
        #expect(stored(core)?.visionLenses.isEmpty != false)
        lens(core, [:])
        #expect(kept(core, [Self.lenses]) == [Self.lenses])
        #expect(stored(core)?.visionLenses.map(\.name) == ["Writing"])
    }

    /// Work leaves out the stored lens a command then deletes.
    private func deletedLens() throws -> KiwiCore {
        let core = try KeepFixture.core()
        lens(core, [:])
        #expect(kept(core, [Self.lenses]) == [Self.lenses])
        var work = try core.profiles.read(name: "Work")
        work.lensReach = [
            VisionLens.reachKey("Writing"): false,
            VisionLens.reachKey("Mail"): false,
        ]
        try core.profiles.write(work)
        #expect(
            core.execute(
                "kiwivision.delete_lens",
                args: [.string("Writing")]
            ).isSuccess
        )
        // The command alone leaves the file's mark.
        #expect(try core.profiles.read(name: "Work").lensReach?.count == 2)
        return core
    }

    @Test("a failed list write leaves the marks")
    func failedWriteKeepsMarks() throws {
        let core = try deletedLens()
        try withoutWrites(core) {
            #expect(kept(core, [Self.lenses]).isEmpty)
        }
        #expect(stored(core)?.visionLenses.map(\.name) == ["Writing"])
        #expect(try core.profiles.read(name: "Work").lensReach?.count == 2)
    }

    @Test("a kept deletion clears the lens's marks")
    func deletionClearsMarks() throws {
        let core = try deletedLens()
        #expect(kept(core, [Self.lenses]) == [Self.lenses])
        #expect(stored(core)?.visionLenses.isEmpty != false)
        #expect(
            try core.profiles.read(name: "Work").lensReach
                == [VisionLens.reachKey("Mail"): false]
        )
    }
}
