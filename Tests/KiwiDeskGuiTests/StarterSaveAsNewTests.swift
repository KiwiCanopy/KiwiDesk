import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// While the Starter is loaded the Settings Save is Save as New
/// Profile…, and that Save makes the user's own profile live
/// (#3644 ▸ newcomers ruling 5).
@Suite("Starter Save as New (#3644)", .serialized)
@MainActor
struct StarterSaveAsNewTests {
    private let screen = Display(
        id: DisplayID(1),
        name: "BUILTIN",
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
    )

    /// A model over a core seeded onto the Starter, tiling.
    private func makeModel() throws -> SettingsModel {
        let core = makeTestCore()
        try core.saveGuiConfig(GuiConfig())
        core.handle(.displaysChanged([screen]))
        core.seedFirstRunStarterProfile()
        #expect(core.profiles.activeIsStarterSetup)
        let model = makeTestModel(core: core)
        model.coreHold = .running
        model.reload()
        return model
    }

    @Test("the Starter's Save is Save as New Profile…")
    func starterSaveIsSaveAsNew() throws {
        LocalizationManager.shared.select("en")
        let model = try makeModel()
        #expect(model.activeProfile != nil)
        #expect(model.starterLoaded)
        #expect(model.primarySaveAction == .saveAsNewProfile)
        #expect(model.primarySaveLabel == "Save as New Profile…")
    }

    /// The control: a profile of the user's own keeps plain Save.
    @Test("a profile of the user's own keeps Save")
    func ownProfileKeepsSave() throws {
        let model = try makeModel()
        model.saveAsNewProfile(named: "My Setup")
        #expect(model.core.profiles.currentName == "My Setup")
        #expect(!model.core.profiles.activeIsStarterSetup)
        model.reload()
        #expect(!model.starterLoaded)
        #expect(model.primarySaveAction == .updateActiveProfile)
    }

    /// The banner's Starter while another profile is live: its Save
    /// is a copy, never a write of the Starter.
    @Test("a stored Starter's Save is Save as New Profile…")
    func storedStarterSavesACopy() throws {
        LocalizationManager.shared.select("en")
        let model = try makeModel()
        let starter = try #require(model.core.profiles.currentName)
        model.saveAsNewProfile(named: "My Setup")
        model.selectEditTarget(starter)
        #expect(model.editingStarter)
        #expect(model.primarySaveAction == .copyStoredStarter)
        #expect(model.primarySaveLabel == "Save as New Profile…")
        // The control: another stored profile keeps its Save.
        model.selectEditTarget(nil)
        model.saveAsNewProfile(named: "Other")
        model.selectEditTarget("My Setup")
        #expect(!model.editingStarter)
        #expect(model.primarySaveAction == .updateStoredProfile)
    }

    /// A rule the Starter keeps as its own, edited on its page, goes
    /// with the Save as New into the user's profile.
    @Test("a Save as New writes the page's own rule into the new profile")
    func ownRuleFollowsTheSave() throws {
        let model = try makeModel()
        let core = model.core
        let starter = try #require(core.profiles.currentName)
        var stored = try core.profiles.read(name: starter)
        stored.appRules = AppRuleOverride(rules: ["com.example.a": "1"])
        try core.profiles.write(stored)
        model.reload()
        model.config.appRules["com.example.a"] = SpaceID("2")
        model.saveAsNewProfile(named: "My Setup")
        let mine = try core.profiles.read(name: "My Setup")
        #expect(mine.appRules?.rules["com.example.a"] == SpaceID("2"))
        let after = try core.profiles.read(name: starter)
        #expect(after.appRules?.rules["com.example.a"] == SpaceID("1"))
    }

    /// A pick naming the Starter on its own page never reaches the
    /// Starter on a Save as New: the edit lands in the new profile
    /// and the shared base. The page's own edit lands on the page
    /// whatever its pick names, so the pick's handover itself is
    /// held by `handingReachesEveryFamily`.
    @Test("a reach pick naming the Starter leaves the Starter as it was")
    func reachTickFollowsTheSave() throws {
        let model = try makeModel()
        let core = model.core
        let starter = try #require(core.profiles.currentName)
        var stored = try core.profiles.read(name: starter)
        stored.appRules = AppRuleOverride(rules: ["com.example.b": "1"])
        try core.profiles.write(stored)
        model.reload()
        model.config.appRules["com.example.b"] = SpaceID("2")
        model.reachEdits.reach[.space] = [
            "com.example.b": .shared(joining: [starter])
        ]
        model.saveAsNewProfile(named: "My Setup")
        let mine = try core.profiles.read(name: "My Setup")
        #expect(mine.appRules?.rules["com.example.b"] == nil)
        let base = core.guiConfigStore.load()?.appRules["com.example.b"]
        #expect(base == SpaceID("2"))
        let after = try core.profiles.read(name: starter)
        #expect(after.appRules?.rules["com.example.b"] == SpaceID("1"))
    }

    @Test("a stored Starter's copy says why a checklist change waits")
    func starterCopyWaitSays() throws {
        let model = try makeModel()
        let starter = try #require(model.core.profiles.currentName)
        model.saveAsNewProfile(named: "My Setup")
        model.selectEditTarget(starter)
        #expect(model.primarySaveBlockedReason == nil)
        model.reachEdits.reach[.space] = [
            "com.example.c": .listed(["My Setup"])
        ]
        #expect(model.primarySaveBlockedReason != nil)
    }

    /// Every pick naming the Starter moves: a rule's reach, a
    /// layer's holders and a lens's reach.
    @Test("handing the Starter's picks reaches every family")
    func handingReachesEveryFamily() {
        var edits = RuleReachEdits()
        edits.reach[.space] = ["a": .listed(["Starter", "Work"])]
        edits.layers["L"] = LayerEdit(
            stored: nil,
            members: LayerMembers(shared: false, profiles: ["Starter"])
        )
        var lenses = LensEdits(stored: [])
        lenses.reach["Writing"] = ["Starter"]
        edits.lenses = lenses
        let handed = edits.handing("Starter", to: "Mine")
        #expect(handed.reach[.space]?["a"] == .listed(["Mine", "Work"]))
        #expect(handed.layers["L"]?.members?.profiles == ["Mine"])
        #expect(handed.lenses?.reach["Writing"] == ["Mine"])
    }

    /// A look switch staged for the Starter lands on the new
    /// profile; the Starter keeps the switch it had.
    @Test("a staged look switch follows the Save as New")
    func lookSwitchFollowsTheSave() throws {
        let model = try makeModel()
        let core = model.core
        let starter = try #require(core.profiles.currentName)
        let follows = try #require(core.lookReach()[starter])
        model.setLookFollows(starter, !follows)
        model.saveAsNewProfile(named: "My Setup")
        #expect(core.lookReach()[starter] == follows)
        #expect(core.lookReach()["My Setup"] == !follows)
    }
}
