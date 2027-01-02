import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Save whose rename landed and whose rules were refused (#4485).
extension SpaceRenameReachTests {
    /// Space 5 is Five in Work's file. Another rule's edit has to write
    /// Home, whose file a newer build holds; `old` is what it held.
    private func refused() throws -> (model: SettingsModel, old: Data) {
        let model = try makeModel(
            work: ["1", "2", "5"],
            rules: [Self.other: "1"]
        )
        let url = try model.core.profiles.fileURL(name: "Home")
        let old = try Data(contentsOf: url)
        var json = try #require(
            try JSONSerialization.jsonObject(with: old) as? [String: Any]
        )
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.setAllProfiles(.space, Self.other, false)
        model.config.appRules[Self.other] = "2"
        json["format"] = Profile.currentFormat + 1
        try JSONSerialization.data(withJSONObject: json).write(to: url)
        model.updateActiveProfile()
        try #require(model.profileWarning != nil)
        try #require(
            try model.core.profiles.read(name: "Work").spaces
                == ["1", "2", "Five"]
        )
        #expect(held(model, "Work") == all("Five"))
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
