import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A rule write that fails on another profile stops the Save: the
/// rules and the globals beside them stay unsaved, and no config load
/// moves the page (#4071, #1393).
@Suite("A failed rule Save keeps the rule edits (#4071)", .serialized)
@MainActor
struct FailedRuleSaveKeepsEditsTests {
    private static let ignored = ["com.example.ignored"]
    private static let spaces = ["1", "2", "3"].map { SpaceID($0) }

    /// `Work` is loaded; `other` takes rules through the checklist.
    private func makeModel(
        _ other: String = "Home",
        own: AppRuleOverride? = nil
    ) throws -> SettingsModel {
        let core = makeTestCore()
        core.onLog = { _ in }
        var config = GuiConfig()
        config.spaces = Self.spaces
        config.appRules = ["mail": SpaceID("1")]
        try core.guiConfigStore.save(config)
        for name in [other, "Work"] {
            var profile = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: [])],
                spaces: Self.spaces,
                spaceModes: [:],
                settings: TilingSettings()
            )
            profile.appRules = own
            try core.profiles.save(profile)
        }
        let model = makeTestModel(core: core)
        model.reload()
        #expect(core.profiles.currentName == "Work")
        return model
    }

    /// A newer build's file over `other`, which no write replaces.
    private func stampNewer(
        _ model: SettingsModel,
        _ other: String = "Home"
    ) throws -> Data {
        let url = try model.core.profiles.fileURL(name: other)
        let old = try Data(contentsOf: url)
        var json = try #require(
            try JSONSerialization.jsonObject(with: old)
                as? [String: Any]
        )
        json["format"] = Profile.currentFormat + 1
        try JSONSerialization.data(withJSONObject: json).write(to: url)
        return old
    }

    /// A file that reads and takes no write.
    private func lock(_ url: URL, _ locked: Bool) throws {
        try FileManager.default.setAttributes(
            [.immutable: locked],
            ofItemAtPath: url.path
        )
    }

    /// Mail into Space 2 on both profiles, off the shared base, plus
    /// a global beside it.
    private func edit(_ model: SettingsModel) {
        model.setAllProfiles(.space, "mail", false)
        model.config.appRules["mail"] = SpaceID("2")
        model.config.ignoreRules = Self.ignored
        #expect(model.isDirty)
    }

    private func expectKept(_ model: SettingsModel) {
        #expect(model.profileWarning != nil)
        #expect(model.isDirty)
        #expect(model.config.appRules["mail"] == SpaceID("2"))
        #expect(model.config.ignoreRules == Self.ignored)
        #expect(!model.reachEdits.isEmpty)
        let stored = model.core.guiConfigStore.load()
        #expect(stored?.appRules["mail"] == SpaceID("1"))
        #expect(stored?.ignoreRules == [])
        #expect(model.cleanConfig.ignoreRules == [])
    }

    /// `Home` is refused before any file is written. `Zoo` still reads
    /// and is last in name order, so `Work`'s file landed by then.
    @Test(
        "the live Save, and the retry once the file takes a write",
        arguments: ["Home", "Zoo"]
    )
    func liveSaveKeepsTheEdits(other: String) throws {
        let model = try makeModel(other)
        edit(model)
        let url = try model.core.profiles.fileURL(name: other)
        let old = try Data(contentsOf: url)
        if other == "Zoo" {
            try lock(url, true)
        } else {
            _ = try stampNewer(model, other)
        }
        defer { try? lock(url, false) }

        model.updateActiveProfile()
        expectKept(model)
        // Pressed again while the file still refuses: no Save.
        model.updateActiveProfile()
        expectKept(model)

        try lock(url, false)
        try old.write(to: url)
        model.updateActiveProfile()

        #expect(!model.isDirty)
        #expect(model.config.appRules["mail"] == SpaceID("2"))
        #expect(
            model.core.guiConfigStore.load()?.ignoreRules == Self.ignored
        )
        for name in [other, "Work"] {
            #expect(
                try model.core.profiles.read(name: name).appRules
                    == AppRuleOverride(rules: ["mail": SpaceID("2")])
            )
        }
    }

    /// A value edit carries no pick: its reach is read off the stored
    /// table, which must still hold the refused profile.
    @Test(
        "a plain value edit on a rule both profiles own",
        arguments: ["Home", "Zoo"]
    )
    func valueEditKeepsItsReach(other: String) throws {
        let own = AppRuleOverride(rules: ["chat": SpaceID("1")])
        let model = try makeModel(other, own: own)
        model.config.appRules["chat"] = SpaceID("2")
        let old = try stampNewer(model, other)

        model.updateActiveProfile()

        #expect(model.isDirty)
        #expect(model.config.appRules["chat"] == SpaceID("2"))

        try old.write(to: model.core.profiles.fileURL(name: other))
        model.updateActiveProfile()

        #expect(!model.isDirty)
        for name in [other, "Work"] {
            #expect(
                try model.core.profiles.read(name: name).appRules
                    == AppRuleOverride(rules: ["chat": SpaceID("2")])
            )
        }
    }

    /// An AI app's keep and a synced change each re-read the tables
    /// under the kept edits while "Home" does not decode.
    @Test(
        "an outside write keeps the refused profile in reach",
        arguments: [false, true]
    )
    func outsideWriteKeepsTheReach(synced: Bool) throws {
        let own = AppRuleOverride(rules: ["chat": SpaceID("1")])
        let model = try makeModel(own: own)
        model.config.appRules["chat"] = SpaceID("2")
        let old = try stampNewer(model)
        model.updateActiveProfile()
        #expect(model.isDirty)

        if synced {
            model.adoptSyncedChange(SyncedChange(paths: [], mac: nil))
        } else {
            model.adoptRuleKeep()
        }

        #expect(model.config.appRules["chat"] == SpaceID("2"))
        try old.write(to: model.core.profiles.fileURL(name: "Home"))
        model.updateActiveProfile()

        #expect(!model.isDirty)
        for name in ["Home", "Work"] {
            #expect(
                try model.core.profiles.read(name: name).appRules
                    == AppRuleOverride(rules: ["chat": SpaceID("2")])
            )
        }
    }

    /// The page is a stored profile, and `Zoo` does not decode.
    @Test("a stored profile's Save reaches every profile on the retry")
    func storedSaveKeepsItsReach() throws {
        let own = AppRuleOverride(rules: ["chat": SpaceID("1")])
        let model = try makeModel("Zoo", own: own)
        let profiles = model.core.profiles
        var page = try profiles.read(name: "Work")
        page.name = "Away"
        page.id = .fresh()
        try profiles.write(page)
        model.reload()
        model.selectEditTarget("Away")
        #expect(model.editingStoredProfile)
        model.config.appRules["chat"] = SpaceID("2")
        let old = try stampNewer(model, "Zoo")

        model.saveEditedProfile()

        #expect(model.profileWarning != nil)
        #expect(model.isDirty)
        #expect(model.config.appRules["chat"] == SpaceID("2"))

        try old.write(to: profiles.fileURL(name: "Zoo"))
        model.saveEditedProfile()

        #expect(!model.isDirty)
        for name in ["Away", "Work", "Zoo"] {
            #expect(
                try profiles.read(name: name).appRules
                    == AppRuleOverride(rules: ["chat": SpaceID("2")])
            )
        }
    }

    /// Writing a binding can load another profile, so it waits for
    /// the rules.
    @Test("a Desktop binding waits beside the kept rules")
    func bindingWaits() throws {
        let model = try makeModel()
        edit(model)
        model.config.profileBindings[.number(2)] =
            DesktopBinding(profile: "Work", desktop: 2)
        let old = try stampNewer(model)
        let file = model.core.guiConfigStore.bindingsFile

        model.updateActiveProfile()

        expectKept(model)
        let row = try #require(model.config.profileBindings[.number(2)])
        #expect(model.bindingReadings[row] != nil)
        #expect(file.load().profileBindings[.number(2)] == nil)

        try old.write(to: model.core.profiles.fileURL(name: "Home"))
        model.updateActiveProfile()

        #expect(!model.isDirty)
        #expect(file.load().profileBindings[.number(2)] != nil)
    }

    @Test("the globals-only Save")
    func globalsSaveKeepsTheEdits() throws {
        let model = try makeModel()
        edit(model)
        _ = try stampNewer(model)

        model.saveGlobals(mergingLiveSpaces: true)

        expectKept(model)
    }

    /// The profile landed, so its Space list is stored even though
    /// the Save stopped before its own globals write.
    @Test("a Space deleted beside refused rules is stored")
    func spaceDeleteLands() throws {
        let model = try makeModel()
        edit(model)
        let kept = Array(Self.spaces.prefix(2))
        model.config.spaces = kept
        _ = try stampNewer(model)

        model.updateActiveProfile()

        expectKept(model)
        #expect(model.config.spaces == kept)
        #expect(model.core.guiConfigStore.load()?.spaces == kept)
    }

    /// The current Desktop is bound to "Bound", and Work was loaded by
    /// hand: any config load in the Save would load "Bound".
    @Test("a refused Save loads no bound profile under the page")
    func noBoundProfileLoads() throws {
        let model = try makeModel()
        let core = model.core
        var bound = try core.profiles.read(name: "Work")
        bound.name = "Bound"
        bound.id = .fresh()
        try core.profiles.write(bound)
        let desktop = DesktopSnapshot(
            authority: 1,
            mainUUID: "UUID-A",
            mainCurrentSpace: 11,
            currentSpaces: ["UUID-A": 11],
            spaces: [
                NativeSpace(id: 11, displayUUID: "UUID-A", isCurrent: true)
            ]
        )
        core.desktopMemory.readDesktops = { desktop }
        let key = try #require(desktop.keys(of: 11).first)
        try core.guiConfigStore.saveBindings([
            key: DesktopBinding(profile: "Bound", desktop: 1)
        ])
        // The control: a config load does load it.
        core.loadConfig()
        try #require(core.profiles.currentName == "Bound")
        _ = core.execute("load_profile", args: [.string("Work")])
        try #require(core.profiles.currentName == "Work")
        model.reload()
        edit(model)
        _ = try stampNewer(model)

        model.updateActiveProfile()

        #expect(core.profiles.currentName == "Work")
        #expect(!model.pageMoved)
        expectKept(model)
    }

    /// Save as New makes its own profile current, so the kept rules
    /// name a page that is gone and the next Save refuses.
    @Test("rules kept past a Save as New refuse the next Save")
    func savedAsNewRefuses() throws {
        let model = try makeModel()
        edit(model)
        let old = try stampNewer(model)

        model.saveAsNewProfile(named: "Fresh")

        #expect(model.core.profiles.currentName == "Fresh")
        #expect(model.pageMoved)
        #expect(model.config.appRules["mail"] == SpaceID("2"))
        let before = try model.core.profiles.read(name: "Fresh").appRules
        try old.write(to: model.core.profiles.fileURL(name: "Home"))

        model.updateActiveProfile()

        #expect(model.isDirty)
        #expect(
            try model.core.profiles.read(name: "Fresh").appRules == before
        )
        #expect(
            model.core.guiConfigStore.load()?.appRules["mail"]
                == SpaceID("1")
        )
    }
}
