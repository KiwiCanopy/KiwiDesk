import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What the row says of a shortcut only another profile has (#4400).
extension SharedKeyTakenTests {
    /// The unticked box names it as in the way, the ticked one as lost,
    /// and never both.
    @Test("a tick keeps naming the shortcut it takes")
    func tickNamesIt() throws {
        let calendar = KeyBinding(combo: "alt+m", lua: "print(4)")
        let model = try makeModel(work: [Self.mine], home: [calendar])
        let row = try id(model, Self.mine.lua)
        let before = try #require(model.keyReach(row))
        let name = try #require(before.takenBy["Home"])
        #expect(before.evicted.isEmpty)
        #expect(RuleReachWords.warnings(before).isEmpty)

        model.setProfile(.key, row.uuidString, "Home", true)
        let after = try #require(model.keyReach(row))
        #expect(after.evicted == ["Home": name])
        #expect(after.takenBy["Home"] == nil)
        #expect(RuleReachWords.warnings(after).count == 1)

        save(model)
        #expect(try chords(model, "Home", calendar.lua).isEmpty)
        #expect(try chords(model, "Home", Self.mine.lua) == ["alt+m"])
    }
}
