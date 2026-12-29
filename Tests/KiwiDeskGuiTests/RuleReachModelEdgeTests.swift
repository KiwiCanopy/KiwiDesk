import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The review's cases for the draft (#1393): a page pinned to its
/// profile, a left-out profile that stays tickable, and a pill
/// that counts what it lists.
@Suite("Rule reach, draft edge cases (#1393)", .serialized)
@MainActor
struct RuleReachModelEdgeTests {
    /// gui.json opens Mail in Space 1; Work (loaded) opens Spotify
    /// in Space 2 on its own; Home is stored and leaves Mail out.
    private func makeModel() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.appRules = ["mail": SpaceID("1")]
        try core.guiConfigStore.save(config)
        try core.profiles.save(
            profile("Work", AppRuleOverride(rules: ["spotify": "2"]))
        )
        try core.profiles.write(
            profile("Home", AppRuleOverride(rules: ["mail": nil]))
        )
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func profile(_ name: String, _ rules: AppRuleOverride?)
        -> Profile
    {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1"), SpaceID("2")],
            spaceModes: [:],
            settings: TilingSettings(),
            appRules: rules
        )
    }

    @Test("Save as New from the loaded page keeps its rules its own")
    func saveAsNewKeepsPageRules() throws {
        let model = try makeModel()
        #expect(model.config.appRules["spotify"] == SpaceID("2"))

        // Makes "Copy" current mid-save; the page stays Work's.
        model.saveAsNewProfile(named: "Copy")

        let base = model.core.guiConfigStore.load()?.appRules ?? [:]
        #expect(base["spotify"] == nil)
        #expect(base["mail"] == SpaceID("1"))
        let work = try model.core.profiles.read(name: "Work")
        #expect(work.appRules == AppRuleOverride(rules: ["spotify": "2"]))
    }

    @Test("A profile that left the shared rule out stays tickable")
    func leftOutIsTickable() throws {
        let model = try makeModel()
        let row = try #require(model.spaceReach("mail"))
        #expect(row.shared)
        #expect(row.leftOut == ["Home"])
        #expect(row.differing == ["Home"])
        #expect(!row.follows("Home"))
        #expect(!row.isLocked("Home") && row.isLocked("Work"))

        model.setProfile(.space, "mail", "Home", true)
        model.updateActiveProfile()

        #expect(try model.core.profiles.read(name: "Home").appRules == nil)
    }

    @Test("A shared value edit counts the other profiles it moves")
    func countIncludesOtherProfiles() throws {
        let model = try makeModel()
        model.config.appRules["mail"] = SpaceID("2")
        // Work's own row plus nothing else follows the base here —
        // Home leaves Mail out — so add a follower.
        try model.core.profiles.write(profile("Travel", nil))
        model.reload()
        model.config.appRules["mail"] = SpaceID("2")

        let rows = model.reachDiffRows()
        #expect(rows.contains { $0.label.contains("Travel") })
        #expect(model.draftChangeCount >= 1 + rows.count)
    }

    @Test("A copy waits only on a checklist choice")
    func copyWaitsOnReach() throws {
        let model = try makeModel()
        model.selectEditTarget("Home")
        // A value edit, even to a shared row, is the copy's own.
        model.config.appRules["mail"] = SpaceID("2")
        #expect(!model.copyWaitsOnReach)

        model.config.appRules["spotify"] = SpaceID("2")
        model.setAllProfiles(.space, "spotify", true)

        #expect(model.copyWaitsOnReach)
    }

    /// A pick or removal kept to the page is the copy's own, so it
    /// does not wait, and the copy carries the removal while the
    /// shared base and the other profiles keep the rule; a choice
    /// reaching past the page still waits (#3785).
    @Test("A copy carries a choice kept to its page")
    func copyCarriesPageChoice() throws {
        let model = try makeModel()
        let core = model.core
        var base = try #require(core.guiConfigStore.load())
        base.appRules["slack"] = SpaceID("2")
        try core.guiConfigStore.save(base)
        let workBytes = try Data(
            contentsOf: try core.profiles.fileURL(name: "Work")
        )
        model.reload()
        model.selectEditTarget("Home")
        #expect(model.config.appRules["slack"] == SpaceID("2"))
        model.config.appRules["slack"] = nil
        model.recordRemoval(.space, "slack", .here)
        model.config.appRules["notes"] = SpaceID("2")
        model.setReach(.space, "notes", .listed(["Home"]))
        #expect(!model.copyWaitsOnReach)
        model.saveEditedProfileCopy(named: "Home Copy")
        let copy = try core.profiles.read(name: "Home Copy")
        #expect(copy.appRules?.rules["slack"] == .some(nil))
        #expect(copy.appRules?.rules["notes"] == SpaceID("2"))
        #expect(core.guiConfigStore.load()?.appRules["slack"] == SpaceID("2"))
        #expect(
            try Data(contentsOf: try core.profiles.fileURL(name: "Work"))
                == workBytes
        )

        let other = try makeModel()
        other.selectEditTarget("Home")
        other.reachEdits.removal[.space] = ["mail": .everywhere]
        #expect(other.copyWaitsOnReach)

        let listed = try makeModel()
        listed.selectEditTarget("Home")
        listed.config.appRules["notes"] = SpaceID("2")
        listed.setReach(.space, "notes", .listed(["Home", "Work"]))
        #expect(listed.copyWaitsOnReach)
    }

    /// The predicate above greys the copy button — the wiring,
    /// since a reason nothing reads greys nothing.
    @Test("the copy button reads the reach predicate")
    func copyButtonIsWired() throws {
        let file = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/SettingsFooter+Slots.swift"
            )
        let source = SourceScan.stripComments(
            try String(contentsOf: file, encoding: .utf8)
        )
        #expect(source.contains(".disabled(copyBlockedReason != nil)"))
        #expect(source.contains("guard model.copyWaitsOnReach else"))
    }
}
