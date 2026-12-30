import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Several renames in one draft (#4435).
extension SpaceRenameDiffRowTests {
    /// 1 → 2 → 3 → 1.
    @Test("a longer ring goes back whole, and its words count the others")
    func ringOfThree() throws {
        let model = try makeModel()
        let three = SpaceID("3")
        model.config.spaces.append(three)
        model.cleanConfig = model.config
        let spare = SpaceID("spare")
        model.renameSpace(from: three, to: spare)
        model.renameSpace(from: two, to: three)
        model.renameSpace(from: one, to: two)
        model.renameSpace(from: spare, to: one)
        let names = rows(model)
        #expect(names.map(\.key) == [name, name, name])
        let row = try #require(names.first { $0.instance == "2" })
        #expect(model.canRevert(row))
        let others = model.revertCompanions(row)
        #expect(Set(others) == ["Space name · 1", "Space name · 3"])
        #expect(
            DiffRowRevert.label(for: row, group: false, with: others)
                == "Revert, with other Space names: 2"
        )
        model.revert(row)
        #expect(model.config == model.cleanConfig)
        #expect(rows(model).isEmpty)
    }

    /// Away has Space 1 and no Space 2, so it follows one of the two.
    @Test("each rename's row names the profiles that follow that one")
    func reachPerRename() throws {
        let model = try makeModel(others: ["Away": [one]])
        model.renameSpace(from: one, to: five)
        model.renameSpace(from: two, to: SpaceID("Six"))
        let all = rows(model)
        #expect(all.map(\.key) == [name, name], "\(all.map(\.label))")
        let kept = try #require(all.first { $0.instance == "Five" })
        let follows = try #require(all.first { $0.instance == "Six" })
        #expect(kept.reach == nil)
        #expect(follows.reach == "\(words)All profiles")
    }

    /// Space 1's own values can't list under a name Space 2 has.
    @Test("a deleted Space whose saved name another took comes back")
    func deletedWithNamePassedOn() throws {
        let model = try makeModel()
        model.renameSpace(from: one, to: five)
        model.renameSpace(from: two, to: one)
        model.removeSpace(five)
        let removed = try row(.spaces(.spaceList), model)
        #expect(removed.instance == "1")
        #expect(try row(name, model).instance == "1")
        model.revert(removed)
        #expect(model.config.spaces == [five, one])
        #expect(model.config.spaceModes == [five: .monocle])
        #expect(rows(model).map(\.key) == [name, name])
        model.revertSpaceNames()
        #expect(model.config == model.cleanConfig)
    }

    /// The saved name is the new Space's now, so what still names the
    /// deleted one lists as it is.
    @Test("a Space added under a deleted one's saved name ends its replay")
    func savedNameTaken() throws {
        let model = try makeModel()
        model.renameSpace(from: one, to: five)
        model.removeSpace(five)
        model.config.spaces.append(one)
        #expect(model.replayedSpaces.isEmpty)
        #expect(!rows(model).contains { $0.key == name })
    }
}

extension SpaceRenameReachTests {
    /// A second replay of the swap would trade the landed names back.
    @Test("rules that landed under swapped names list no rows (#4435)")
    func landedSwapListsNoRules() throws {
        let model = try makeModel(
            editing: "Home",
            rules: ["com.example.other": "1"]
        )
        model.renameSpace(from: "1", to: "spare")
        model.renameSpace(from: "5", to: "1")
        model.renameSpace(from: "spare", to: "5")
        let names = [SettingKey](repeating: .spaces(.spacesName), count: 2)
        let before = SettingsDiffRowSource.rows(for: model)
        #expect(before.map(\.key) == names, "\(before.map(\.label))")
        #expect(model.saveRuleReach() == .landed)
        model.adoptRuleHalf()
        let after = SettingsDiffRowSource.rows(for: model)
        #expect(after.map(\.key) == names, "\(after.map(\.label))")
    }
}
