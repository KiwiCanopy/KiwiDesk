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
        try core.saveGuiConfig(GuiConfig(), keepingLiveModesExcept: [])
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
        // A pick kept to the Starter's page is the copy's own (#3785).
        model.config.appRules["com.example.c"] = SpaceID("2")
        model.reachEdits.reach[.space] = [
            "com.example.c": .listed([starter])
        ]
        model.recomputeDirty()
        #expect(model.primarySaveBlockedReason == nil)
        #expect(model.primarySaveEnabled)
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
        guard let follows = core.lookReach()[starter] else {
            Issue.record("the Starter has no look switch")
            return
        }
        model.setLookFollows(starter, !follows)
        model.saveAsNewProfile(named: "My Setup")
        #expect(core.lookReach()[starter] == follows)
        #expect(core.lookReach()["My Setup"] == !follows)
    }

    /// A draft changing only `gui.json` globals saves plainly: the
    /// globals file takes it, the Starter's file and the profile
    /// list stay as they were (#3759).
    @Test("a globals-only draft on the Starter saves plainly")
    func globalsOnlySavesPlainly() throws {
        LocalizationManager.shared.select("en")
        let model = try makeModel()
        let core = model.core
        let starter = try #require(core.profiles.currentName)
        let starterFile = try core.profiles.fileURL(name: starter)
        let starterBytes = try Data(contentsOf: starterFile)
        let profiles = core.profiles.list()
        let wrap: FocusWrap =
            model.config.focusWrap == .off ? .thisScreen : .off
        model.config.focusWrap = wrap
        #expect(model.primarySaveAction == .saveGlobalsOnStarter)
        #expect(model.primarySaveLabel == "Save")
        #expect(model.primarySaveEnabled)
        model.performPrimarySave()
        #expect(!model.newProfileNamingRequested)
        #expect(core.guiConfigStore.load()?.focusWrap == wrap)
        #expect(try Data(contentsOf: starterFile) == starterBytes)
        #expect(core.profiles.list() == profiles)
        #expect(!model.isDirty)
    }

    /// A draft changing a global and a profile-owned value is
    /// Save as New Profile… whole.
    @Test("a mixed draft on the Starter stays Save as New")
    func mixedDraftSavesAsNew() throws {
        let model = try makeModel()
        model.config.focusWrap =
            model.config.focusWrap == .off ? .thisScreen : .off
        model.config.settings.gapsGlobal.inner.horizontal += 7
        #expect(model.globalsChanged)
        #expect(model.profileOwnedChanged)
        #expect(model.primarySaveAction == .saveAsNewProfile)
    }

    /// A staged look switch writes the Starter's file, so beside a
    /// global it makes the draft Save as New too.
    @Test("a staged look switch beside a global stays Save as New")
    func lookSwitchBesideGlobalSavesAsNew() throws {
        let model = try makeModel()
        let starter = try #require(model.core.profiles.currentName)
        guard let follows = model.core.lookReach()[starter] else {
            Issue.record("the Starter has no look switch")
            return
        }
        model.config.focusWrap =
            model.config.focusWrap == .off ? .thisScreen : .off
        #expect(model.primarySaveAction == .saveGlobalsOnStarter)
        model.setLookFollows(starter, !follows)
        #expect(model.primarySaveAction == .saveAsNewProfile)
    }

    /// The Starter's globals Save writes no live Space: Keep
    /// declares one there, and the merge would stage its mode as a
    /// profile change the Save leaves behind.
    @Test("the Starter's globals Save merges no live Space")
    func globalsSaveMergesNoLiveSpace() throws {
        let model = try makeModel()
        let core = model.core
        core.state.workspaces.ensureSpace(SpaceID("net"))
        core.initDeclaredSpaces.insert(SpaceID("net"))
        model.config.focusWrap =
            model.config.focusWrap == .off ? .thisScreen : .off
        #expect(model.primarySaveAction == .saveGlobalsOnStarter)
        model.performPrimarySave()
        let stored = core.guiConfigStore.load()?.spaces ?? []
        #expect(!stored.contains(SpaceID("net")))
        #expect(!model.isDirty)
    }

    /// A global the Starter overrides lands in the Starter's own
    /// file, so its edit is Save as New.
    @Test("an edit to a global the Starter overrides is Save as New")
    func starterOverrideSavesAsNew() throws {
        let model = try makeModel()
        let core = model.core
        let starter = try #require(core.profiles.currentName)
        var stored = try core.profiles.read(name: starter)
        stored.focusWrap = .off
        try core.profiles.write(stored)
        model.reload()
        #expect(model.config.focusWrap == .off)
        model.config.focusWrap = .thisScreen
        #expect(model.primarySaveAction == .saveAsNewProfile)
    }

    /// A new rule reaching only the Starter writes its file too.
    @Test("a rule reaching only the Starter is Save as New")
    func ruleReachingStarterSavesAsNew() throws {
        let model = try makeModel()
        let starter = try #require(model.core.profiles.currentName)
        model.config.appRules["com.example.c"] = SpaceID("2")
        model.reachEdits.reach[.space] = [
            "com.example.c": .listed([starter])
        ]
        model.recomputeDirty()
        #expect(model.primarySaveAction == .saveAsNewProfile)
    }

    /// Stores a second profile of the user's own, beside the
    /// Starter, and returns its file's URL.
    private func storeOther(_ core: KiwiCore) throws -> URL {
        let starter = try #require(core.profiles.currentName)
        var other = try core.profiles.read(name: starter)
        other.name = "Other"
        other.isStarterSetup = false
        try core.profiles.write(other)
        return try core.profiles.fileURL(name: "Other")
    }

    /// A new rule reaching every profile lands in `gui.json` alone,
    /// so it saves plainly; its reach row writes no profile (#3785).
    @Test("a new all-profiles rule on the Starter saves plainly")
    func allProfilesRuleSavesPlainly() throws {
        let model = try makeModel()
        let core = model.core
        let starter = try #require(core.profiles.currentName)
        let starterFile = try core.profiles.fileURL(name: starter)
        let starterBytes = try Data(contentsOf: starterFile)
        let otherFile = try storeOther(core)
        let otherBytes = try Data(contentsOf: otherFile)
        model.reload()
        model.config.floatRules.append("com.example.float")
        model.config.appRules["com.example.app"] = SpaceID("2")
        model.recomputeDirty()
        #expect(model.stagedOutsideConfig > 0)
        #expect(model.primarySaveAction == .saveGlobalsOnStarter)
        model.performPrimarySave()
        #expect(!model.newProfileNamingRequested)
        let saved = core.guiConfigStore.load()
        #expect(saved?.floatRules.contains("com.example.float") == true)
        #expect(saved?.appRules["com.example.app"] == SpaceID("2"))
        #expect(try Data(contentsOf: starterFile) == starterBytes)
        #expect(try Data(contentsOf: otherFile) == otherBytes)
        #expect(!model.isDirty)
    }

    /// A new all-profiles floating app that another profile lists
    /// on its own re-encodes that profile's file and not the
    /// Starter's, so the Starter's Save is Save as New (#3785).
    @Test("a rule written into another profile is Save as New")
    func ruleReachingOtherSavesAsNew() throws {
        let model = try makeModel()
        let core = model.core
        let starter = try #require(core.profiles.currentName)
        _ = try storeOther(core)
        var other = try core.profiles.read(name: "Other")
        other.floatRules = RuleListOverride(rules: ["com.example.x": true])
        try core.profiles.write(other)
        model.reload()
        model.config.floatRules.append("com.example.x")
        model.recomputeDirty()
        let reach = try #require(model.pendingReach)
        #expect(!reach.writesProfile(starter))
        #expect(reach.writesProfile("Other"))
        #expect(model.primarySaveAction == .saveAsNewProfile)
    }

    /// The rules go with the new profile, so a refused write leaves
    /// them on its page and the next Save lands them (#4071).
    @Test("rules refused on the Starter's Save land on the retry")
    func refusedRulesRetry() throws {
        let model = try makeModel()
        let profiles = model.core.profiles
        let starter = try #require(profiles.currentName)
        var other = try profiles.read(name: starter)
        other.name = "Home"
        other.id = .fresh()
        other.isStarterSetup = false
        try profiles.write(other)
        model.reload()
        let space = try #require(model.config.spaces.first)
        model.config.appRules["mail"] = space
        model.setAllProfiles(.space, "mail", false)
        let url = try profiles.fileURL(name: "Home")
        let old = try Data(contentsOf: url)
        try Data("not json".utf8).write(to: url)
        model.saveAsNewProfile(named: "Mine")

        #expect(profiles.currentName == "Mine")
        #expect(model.isDirty)
        #expect(!model.pageMoved)
        #expect(model.config.appRules["mail"] == space)

        try old.write(to: url)
        model.updateActiveProfile()

        #expect(!model.isDirty)
        for name in ["Home", "Mine"] {
            #expect(
                try profiles.read(name: name).appRules
                    == AppRuleOverride(rules: ["mail": space])
            )
        }
    }
}
