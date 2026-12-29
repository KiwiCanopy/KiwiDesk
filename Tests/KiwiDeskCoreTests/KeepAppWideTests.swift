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
        let judge = try KeepFixture.core().keepJudge()
        for id in ["quit", "tiling", "kiwivision", "quit/nope"] {
            let path =
                [KeepRoot.appWide]
                + id.split(separator: "/").map(String.init)
            #expect(judge.verdict(of: path).notKeepable == .unknown, "\(id)")
        }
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
        let verdict = core.keepJudge().verdict(of: KeepJudge.lensPath)
        #expect(verdict.notKeepable == .lensFade)
        #expect(kept(core, [Self.lenses]).isEmpty)
        #expect(stored(core)?.visionLenses.isEmpty != false)
        lens(core, [:])
        #expect(kept(core, [Self.lenses]) == [Self.lenses])
        #expect(stored(core)?.visionLenses.map(\.name) == ["Writing"])
    }

    @Test("a kept deletion clears the lens's marks")
    func deletionClearsMarks() throws {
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
        #expect(kept(core, [Self.lenses]) == [Self.lenses])
        #expect(stored(core)?.visionLenses.isEmpty != false)
        #expect(
            try core.profiles.read(name: "Work").lensReach
                == [VisionLens.reachKey("Mail"): false]
        )
    }
}
