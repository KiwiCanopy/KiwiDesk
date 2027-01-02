import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Save whose rename landed and whose rules were refused (#4485).
extension SpaceRenameReachTests {
    private static let added = "com.example.added"

    /// Space 5 is Five in Work's file. Another rule's edit has to write
    /// Home, whose file a newer build holds; `old` is what it held.
    private func refused(
        as name: SpaceID = "Five",
        home: [SpaceID] = ["1", "5"],
        _ edit: (SettingsModel) -> Void = { _ in }
    ) throws -> (model: SettingsModel, old: Data) {
        let model = try makeModel(
            work: ["1", "2", "5"],
            home: home,
            rules: [Self.other: "1"]
        )
        edit(model)
        let url = try model.core.profiles.fileURL(name: "Home")
        let old = try Data(contentsOf: url)
        var json = try #require(
            try JSONSerialization.jsonObject(with: old) as? [String: Any]
        )
        #expect(model.renameSpace(from: "5", to: name))
        model.setAllProfiles(.space, Self.other, false)
        model.config.appRules[Self.other] = "2"
        json["format"] = Profile.currentFormat + 1
        try JSONSerialization.data(withJSONObject: json).write(to: url)
        model.updateActiveProfile()
        try #require(model.profileWarning != nil)
        try #require(
            try model.core.profiles.read(name: "Work").spaces
                == model.config.spaces
        )
        #expect(held(model, "Work") == all(name.raw))
        return (model, old)
    }

    private func keys(_ model: SettingsModel) -> Set<SettingKey> {
        Set(SettingsDiffRowSource.rows(for: model).map(\.key))
    }

    @Test("after a refused Save a landed rename lists nothing")
    func refusedListsTheEditAlone() throws {
        let (model, old) = try refused()
        let rows = SettingsDiffRowSource.rows(for: model)
        #expect(Set(rows.map(\.key)) == [.appRules(.appRules)])
        #expect(model.diffBaseline.appRules[Self.app] == "Five")
        for row in rows { model.revert(row) }
        #expect(model.config.appRules[Self.other] == "1")
        #expect(held(model, "Work") == all("Five"))
        // The files still owe the rename, so the next Save writes it.
        #expect(model.isDirty)
        try old.write(to: model.core.profiles.fileURL(name: "Home"))
        model.updateActiveProfile()
        #expect(!model.isDirty)
        #expect(held(model, "Work") == all("Five"))
        #expect(held(model, "Home") == all("5"))
    }

    /// Home follows the rename, having no Space 5 of its own.
    @Test("nor for a profile whose entries the rename took along")
    func refusedWithAFollower() throws {
        let (model, _) = try refused(home: ["1"])
        #expect(held(model, "Home") == all("Five"))
        #expect(keys(model) == [.appRules(.appRules)])
    }

    @Test("so does a second refusal, and the retry lands all of it")
    func refusedTwice() throws {
        let (model, old) = try refused()
        #expect(model.renameSpace(from: "Five", to: "Six"))
        #expect(
            keys(model) == [.spaces(.spacesName), .appRules(.appRules)]
        )
        model.updateActiveProfile()
        try #require(model.profileWarning != nil)
        #expect(keys(model) == [.appRules(.appRules)])
        try old.write(to: model.core.profiles.fileURL(name: "Home"))
        model.updateActiveProfile()
        #expect(!model.isDirty)
        #expect(held(model, "Work") == all("Six"))
        #expect(held(model, "Home") == all("5"))
        #expect(
            model.layeredReach?.appRules.resolved(Self.other, for: "Home")
                == "2"
        )
    }

    @Test("the Space list's ↺ goes back to the landed name")
    func refusedThenListReverted() throws {
        let (model, _) = try refused()
        #expect(model.renameSpace(from: "Five", to: "Six"))
        model.revertSpaceList()
        #expect(model.config.spaces == ["1", "2", "Five"])
        #expect(held(model, "Work") == all("Five"))
        #expect(keys(model) == [.appRules(.appRules)])
    }

    /// No rename to the change list before the Save, and one that landed
    /// after it.
    @Test("so does one onto a deleted Space's name")
    func refusedOntoADeletedName() throws {
        let (model, _) = try refused(as: "1") { $0.removeSpace("1") }
        #expect(model.config.spaces == ["2", "1"])
        #expect(model.diffBaseline.appRules[Self.app] == "1")
        #expect(model.diffBaseline.layers == model.config.layers)
        #expect(keys(model) == [.appRules(.appRules)])
    }

    @Test("the renamed Space's tiling start lists nothing")
    func refusedTilingStart() throws {
        let (model, _) = try refused {
            $0.config.settings.tiling.startOverride["5"] = true
            $0.cleanConfig.settings.tiling.startOverride["5"] = true
        }
        #expect(model.config.settings.tiling.startOverride == ["Five": true])
        #expect(
            model.diffBaseline.settings.tiling.startOverride == ["Five": true]
        )
        #expect(keys(model) == [.appRules(.appRules)])
    }

    /// A new Space's rule names it as the files name the renamed one.
    @Test("the Space list's ↺ leaves a new Space on the old name its rule")
    func refusedThenNameReused() throws {
        let (model, _) = try refused()
        model.config.spaces.append("5")
        model.config.appRules[Self.added] = "5"
        model.updateActiveProfile()
        try #require(model.profileWarning != nil)
        try #require(model.cleanConfig.spaces.contains("5"))
        #expect(model.renameSpace(from: "2", to: "Two"))
        model.revertSpaceList()
        #expect(model.config.appRules[Self.added] == "5")
        #expect(held(model, "Work") == all("Five"))
    }

    @Test("a name a landed Space gave up goes to the next one alone")
    func landedNameTaken() throws {
        let (model, _) = try refused()
        model.removeSpace("Five")
        #expect(model.renameSpace(from: "1", to: "Five"))
        #expect(model.draftLog.fromFiles(["1": "Five"]) == ["1": "Five"])
        #expect(model.draftLog.fromFiles([:]) == ["5": "Five"])
    }

    /// The write a paused KiwiDesk does, which reloads nothing.
    @Test("a Save that lands the rules without a reload drops the names")
    func landedByGlobals() throws {
        let (model, old) = try refused {
            $0.config.settings.tiling.startOverride["5"] = true
            $0.cleanConfig.settings.tiling.startOverride["5"] = true
        }
        try #require(!model.draftLog.renames.landedSpaces.isEmpty)
        try old.write(to: model.core.profiles.fileURL(name: "Home"))
        model.profileWarning = nil
        model.saveGlobals(mergingLiveSpaces: false)
        #expect(model.profileWarning == nil)
        #expect(model.draftLog.renames.landedSpaces.isEmpty)
        #expect(
            model.diffBaseline.settings.tiling.startOverride == ["Five": true]
        )
    }

    @Test("a swap that landed lists nothing either")
    func refusedSwap() throws {
        let model = try makeModel(rules: [Self.other: "1"])
        model.renameSpace(from: "5", to: "spare")
        model.renameSpace(from: "1", to: "5")
        model.renameSpace(from: "spare", to: "1")
        let half = model.heldRuleHalf
        // What the reload does where the profile landed.
        model.cleanConfig.spaces = model.config.spaces
        model.draftLog = DraftLog()
        model.restoreRuleHalf(half)
        #expect(model.config.appRules == [Self.app: "1", Self.other: "5"])
        #expect(keys(model).isEmpty)
    }
}
