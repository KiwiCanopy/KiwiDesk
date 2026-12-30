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

    /// Away gets a "1" of its own beside the one it keeps.
    @Test("a swap's rows tell the profile that has one name apart")
    func reachOfASwap() throws {
        let model = try makeModel(others: ["Away": [one]])
        model.renameSpace(from: one, to: five)
        model.renameSpace(from: two, to: one)
        model.renameSpace(from: five, to: two)
        let all = rows(model)
        #expect(all.map(\.key) == [name, name], "\(all.map(\.label))")
        let kept = try #require(all.first { $0.instance == "2" })
        let follows = try #require(all.first { $0.instance == "1" })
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
        for saved in [two, one] {
            let names = rows(model)
            model.revert(
                try #require(
                    names.first {
                        $0.revert
                            == .spaceName(
                                stored: saved,
                                page: saved == two ? one : five
                            )
                    }
                )
            )
        }
        #expect(model.config == model.cleanConfig)
    }

    /// The deleted Space 2 left its shortcut under the name "1".
    @Test("a saved name a deleted Space's entries have is not free")
    func deletedHoldsTheName() throws {
        let model = try makeModel()
        model.renameSpace(from: one, to: five)
        model.renameSpace(from: two, to: one)
        model.removeSpace(one)
        #expect(!model.canRevert(try row(name, model)))
        // A new Space 2 ends that rename's replay, not its entries.
        model.config.spaces.append(two)
        #expect(!model.canRevert(try row(name, model)))
        model.config.removeSpace(two)
        model.revert(try row(.spaces(.spaceList), model))
        #expect(model.config.spaces == [five, two])
        #expect(rows(model).contains(where: model.canRevert))
    }

    @Test("theirs for the Space list takes every rename back")
    func theirsTakesNamesBack() throws {
        let edits: [(SettingsModel) -> Void] = [
            {
                $0.renameSpace(from: self.one, to: self.five)
                $0.removeSpace(self.five)
            },
            {
                $0.removeSpace(self.two)
                $0.renameSpace(from: self.one, to: self.two)
            },
            {
                $0.renameSpace(from: self.one, to: self.five)
                $0.config.spaces.append(self.one)
                $0.config.spaceModes[self.one] = .grid
            },
        ]
        for (at, edit) in edits.enumerated() {
            let model = try makeModel()
            // The deleted Space's own, beside one of Space 1, and one
            // of a Space "Five" that another profile has.
            model.config.appRules["com.example.two"] = two
            model.config.appRules["com.example.five"] = five
            model.cleanConfig = model.config
            edit(model)
            model.takeTheirs(.spaces(.spaceList))
            let page = model.config
            let saved = model.cleanConfig
            #expect(page.spaces == saved.spaces, "\(at)")
            #expect(page.appRules == saved.appRules, "\(at)")
            // A shortcut the rename dropped comes back last.
            func rows(_ config: GuiConfig) -> [KeyBinding] {
                config.layers[0].bindings.sorted { $0.combo < $1.combo }
            }
            #expect(rows(page) == rows(saved), "\(at)")
            #expect(page.spaceModes[one] != .grid, "\(at)")
            #expect(model.draftLog.spaces.names.isEmpty, "\(at)")
        }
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
