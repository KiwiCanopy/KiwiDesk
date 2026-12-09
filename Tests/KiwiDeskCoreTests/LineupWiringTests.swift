import Foundation
import Testing

@testable import KiwiDeskCore

/// The doors that carry the stored lineups between the profile, the
/// Settings seed, a Save and a reset, and the runtime merge's
/// reading order (#3821 rulings 15, 16, 17).
@Suite("Lineup wiring (#3821)")
@MainActor
struct LineupWiringTests {
    private func makeCore() -> KiwiCore {
        makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-lineup-\(UUID().uuidString)")
        )
    }

    private func lineup(_ name: String, _ space: String) throws -> Lineup {
        try #require(
            Lineup(
                name: name,
                count: 1,
                cells: [ScreenSlotKey(count: 1, number: 1)!: SpaceID(space)]
            )
        )
    }

    @Test("the Settings seed carries the stored lineups through")
    func seedCarriesStored() throws {
        let core = makeCore()
        var config = GuiConfig()
        config.lineups = [try lineup("Work", "1")]
        core.applyProfileScopedState(from: config)
        let seed = core.guiConfigSeed()
        #expect(seed.lineups.map(\.name) == ["Work"])
        core.applyProfileScopedState(from: seed)
        #expect(core.lineups.stored.map(\.name) == ["Work"])
    }

    @Test("a Save writes the stored lineups, never a declaration")
    func saveWritesStoredOnly() throws {
        let core = makeCore()
        var config = GuiConfig()
        config.lineups = [try lineup("Work", "1")]
        core.applyProfileScopedState(from: config)
        let declared = core.execute(
            "define_lineup",
            args: [.string("Lua"), .object(["1/1": .string("2")])]
        )
        #expect(declared.isSuccess)
        try core.persistProfile(named: "lineups", modes: nil)
        let saved = try core.profiles.read(name: "lineups")
        #expect(saved.lineups?.map(\.name) == ["Work"])
    }

    @Test("applying a profile installs its lineups")
    func applyInstallsStored() throws {
        let core = makeCore()
        var config = GuiConfig()
        config.lineups = [try lineup("Work", "1")]
        core.applyProfileScopedState(from: config)
        try core.persistProfile(named: "lineups", modes: nil)
        let saved = try core.profiles.read(name: "lineups")
        core.applyProfileScopedState(from: GuiConfig())
        #expect(core.lineups.stored.isEmpty)
        core.apply(profile: saved, cause: .event)
        #expect(core.lineups.stored.map(\.name) == ["Work"])
    }

    @Test("Reset All forgets the stored and declared lineups")
    func resetForgets() throws {
        let core = makeCore()
        var config = GuiConfig()
        config.lineups = [try lineup("Work", "1")]
        core.applyProfileScopedState(from: config)
        core.resetAllSettings(trash: { _ in })
        #expect(core.lineups.effective.isEmpty)
    }

    /// Left, middle, right; the middle merges into the right, whose
    /// area now covers its centre, so the middle cell leads.
    @Test("a runtime merge keeps the leading area's cell")
    func runtimeMergeKeepsTheLead() throws {
        let old = ScreenShares(areas: [
            ScreenArea(id: 0, x: 0, y: 0, w: 333, h: 1000),
            ScreenArea(id: 1, x: 333, y: 0, w: 334, h: 1000),
            ScreenArea(id: 2, x: 667, y: 0, w: 333, h: 1000),
        ])
        let new = ScreenShares(areas: [
            ScreenArea(id: 0, x: 0, y: 0, w: 333, h: 1000),
            ScreenArea(id: 2, x: 333, y: 0, w: 667, h: 1000),
        ])
        let remaps = KiwiCore.areaRemaps(
            from: ["1/1": old],
            to: ["1/1": new]
        )
        let remap = try #require(remaps.first)
        #expect(remap.vanishedLeads)
        let middle = try #require(
            ScreenSlotKey(count: 1, number: 1, areaID: 1)
        )
        let right = try #require(
            ScreenSlotKey(count: 1, number: 1, areaID: 2)
        )
        var work = try #require(
            Lineup(
                name: "Work",
                count: 1,
                cells: [middle: SpaceID("5"), right: SpaceID("6")]
            )
        )
        work.apply(remap)
        #expect(work.cells == [right: SpaceID("5")])
    }
}
