import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The trash takes a shortcut from the profiles its label names (#4393).
extension SharedKeyTakenTests {
    /// Leaves the shared row ticked for Work and Home, then trashes it
    /// with the label's answer.
    private func trashForWorkAndHome(_ model: SettingsModel) throws {
        let row = try #require(
            model.config.layers[0].bindings.first {
                $0.lua == Self.safari.lua
            }
        )
        model.setAllProfiles(.key, row.id.uuidString, false)
        model.setProfile(.key, row.id.uuidString, "Travel", false)
        let asked = try #require(model.keyRemovalReach(row))
        #expect(asked.users == ["Work", "Home"])
        model.recordKeyRemoval(row, .everywhere)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
    }

    @Test("a shared row stays in the unticked profile")
    func trashKeepsToTheTicked() throws {
        let model = try makeModel()
        try trashForWorkAndHome(model)
        save(model)
        #expect(try chords(model, "Work").isEmpty)
        #expect(try chords(model, "Home").isEmpty)
        #expect(try chords(model, "Travel") == ["alt+s"])
        let shared = model.core.guiConfigStore.load()?.layers ?? []
        #expect(
            shared.flatMap(\.bindings).map(\.lua) == [Self.safari.lua]
        )
    }

    /// Each profile has ⌥M as a row of its own.
    @Test("a row several profiles own stays in the unticked one")
    func trashOfAnOwnedRow() throws {
        let model = try makeModel(
            work: [Self.mine],
            home: [Self.mine],
            travel: [Self.mine]
        )
        let row = try #require(
            model.config.layers[0].bindings.first {
                $0.lua == Self.mine.lua
            }
        )
        model.setProfile(.key, row.id.uuidString, "Travel", false)
        model.recordKeyRemoval(row, .everywhere)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
        save(model)
        #expect(try chords(model, "Home", Self.mine.lua).isEmpty)
        #expect(try chords(model, "Travel", Self.mine.lua) == ["alt+m"])
    }

    @Test("the ticks decide how far the answer goes")
    func answerNamesTheTicked() {
        let all = ["Work", "Home", "Travel"]
        func answer(_ ticked: RuleReach?) -> RuleRemoval {
            .naming(ticked: ticked, editing: "Work", of: all)
        }
        #expect(answer(nil) == .everywhere)
        #expect(answer(.shared(joining: ["Home"])) == .everywhere)
        #expect(answer(.listed(["Home"])) == .from(["Work", "Home"]))
        #expect(answer(.listed(Set(all))) == .everywhere)
        #expect(answer(.listed(["Work"])) == .here)
    }

    /// Untick and tick again: the label says "every profile".
    @Test("a list of every profile deletes the shared row")
    func trashOfEveryProfile() throws {
        let model = try makeModel()
        let row = try #require(model.config.layers[0].bindings.first)
        model.setAllProfiles(.key, row.id.uuidString, false)
        model.recordKeyRemoval(row, .everywhere)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
        save(model)
        let shared = model.core.guiConfigStore.load()?.layers ?? []
        #expect(shared.flatMap(\.bindings).isEmpty)
        #expect(try chords(model, "Travel").isEmpty)
    }

    /// A Save as New off the Starter hands the draft on.
    @Test("a new profile's name goes into the recorded list")
    func handsTheListOn() {
        var edits = RuleReachEdits()
        edits.removal[.key] = ["a": .from(["Starter", "Work"])]
        #expect(!edits.keepsTo("Starter"))
        let handed = edits.handing("Starter", to: "Mine")
        #expect(handed.removal[.key]?["a"] == .from(["Mine", "Work"]))
    }
}
