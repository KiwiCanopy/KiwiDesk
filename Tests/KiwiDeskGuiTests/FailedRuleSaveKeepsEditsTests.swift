import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A rule write that fails on another profile keeps the rule edits
/// unsaved, while the globals write beside it carries the stored
/// rules (#4071, #1393).
@Suite("A failed rule Save keeps the rule edits (#4071)", .serialized)
@MainActor
struct FailedRuleSaveKeepsEditsTests {
    private static let ignored = ["com.example.ignored"]

    /// `Work` is loaded; `other` takes rules through the checklist.
    private func makeModel(
        _ other: String = "Home",
        own: AppRuleOverride? = nil
    ) throws -> SettingsModel {
        let core = makeTestCore()
        core.onLog = { _ in }
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.appRules = ["mail": SpaceID("1")]
        try core.guiConfigStore.save(config)
        for name in [other, "Work"] {
            var profile = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: [])],
                spaces: [SpaceID("1"), SpaceID("2")],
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
        #expect(!model.reachEdits.isEmpty)
        let stored = model.core.guiConfigStore.load()
        #expect(stored?.appRules["mail"] == SpaceID("1"))
        #expect(stored?.ignoreRules == Self.ignored)
        // Only the rule is left to save.
        #expect(model.cleanConfig.ignoreRules == Self.ignored)
    }

    /// Files are written in name order, so `Zoo` refuses only after
    /// the loaded profile's own file landed.
    @Test(
        "the live Save, and the retry once the file takes a write",
        arguments: ["Home", "Zoo"]
    )
    func liveSaveKeepsTheEdits(other: String) throws {
        let model = try makeModel(other)
        edit(model)
        let old = try stampNewer(model, other)

        model.updateActiveProfile()
        expectKept(model)
        // Pressed again while the file still refuses: no Save.
        model.updateActiveProfile()
        expectKept(model)

        try old.write(to: model.core.profiles.fileURL(name: other))
        model.updateActiveProfile()

        #expect(!model.isDirty)
        #expect(model.config.appRules["mail"] == SpaceID("2"))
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

    @Test("the globals-only Save")
    func globalsSaveKeepsTheEdits() throws {
        let model = try makeModel()
        edit(model)
        _ = try stampNewer(model)

        model.saveGlobals(mergingLiveSpaces: true)

        expectKept(model)
    }

    /// The step length is no rule: dropping the rule half before the
    /// globals write leaves it in.
    @Test("the swipe's step length is saved beside the kept rules")
    func stepLengthLands() throws {
        let model = try makeModel()
        edit(model)
        model.config.scrollGesture.stepLength += 0.25
        let step = model.config.scrollGesture.stepLength
        _ = try stampNewer(model)

        model.updateActiveProfile()

        expectKept(model)
        #expect(model.config.scrollGesture.stepLength == step)
        #expect(model.cleanConfig.scrollGesture.stepLength == step)
    }
}
