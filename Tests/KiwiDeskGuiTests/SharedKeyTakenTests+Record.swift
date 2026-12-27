import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// How long the record of a released key stands (#4382): until an
/// answer, whatever the rows look like meanwhile.
extension SharedKeyTakenTests {
    /// `row` recorded on `combo`, as the recorder's commit does it.
    private func record(
        _ model: SettingsModel,
        _ row: UUID,
        _ combo: String
    ) throws {
        try write(model, row, combo)
        let rows = model.config.layers[0].bindings
        model.noteRecordedCombo(
            try #require(rows.first { $0.id == row }),
            in: rows
        )
    }

    private func add(_ model: SettingsModel, _ lua: String) -> UUID {
        let row = KeyBinding(combo: "", lua: lua)
        model.config.layers[0].bindings.append(row)
        return row.id
    }

    @Test("a row cleared here and given its key again is as it was")
    func clearThenBack() throws {
        let model = try makeModel()
        try clear(model, .here)
        try record(model, id(model), "alt+s")
        #expect(!model.isDirty)
        #expect(try model.keyReach(id(model))?.shared == true)
    }

    @Test("its next key is this page's until a tick says otherwise")
    func clearThenBackThenOn() throws {
        let model = try makeModel()
        try clear(model, .here)
        try record(model, id(model), "alt+s")
        try record(model, id(model), "alt+f")
        #expect(try model.keyReach(id(model))?.users == ["Work"])
        save(model)
        #expect(try chords(model, "Work") == ["alt+f"])
        #expect(try chords(model, "Home") == ["alt+s"])
    }

    /// A second row of the same action takes the key back.
    @Test("a twin of the cleared row takes nothing from the others")
    func twinOnLoadedPage() throws {
        let model = try makeModel()
        try clear(model, .here)
        try record(model, add(model, Self.safari.lua), "alt+s")
        save(model)
        #expect(try chords(model, "Home") == ["alt+s"])
        #expect(try chords(model, "Travel") == ["alt+s"])
    }

    @Test("nor on a stored profile's page")
    func twinOnStoredPage() throws {
        let model = try makeModel()
        model.target = .storedProfile("Home")
        model.reload()
        try clear(model, .here)
        try record(model, add(model, Self.safari.lua), "alt+s")
        model.saveEditedProfile()
        #expect(model.profileWarning == nil)
        #expect(try chords(model, "Home").contains("alt+s"))
        #expect(try chords(model, "Work") == ["alt+s"])
        #expect(try chords(model, "Travel") == ["alt+s"])
    }

    /// Replace takes a Built-in row off the page, so its key recorded
    /// again is a new row, whose × has nothing to ask.
    @Test("a Built-in row back on its key and cleared stays the others'")
    func removedThenBackThenCleared() throws {
        let model = try makeModel(work: [Self.mine])
        let gone = try id(model)
        model.releaseKey(gone)
        model.config.layers[0].bindings.removeAll { $0.id == gone }
        let back = add(model, Self.safari.lua)
        try record(model, back, "alt+s")
        #expect(model.keyReach(back)?.shared == true)
        try clear(model, .everywhere)
        save(model)
        #expect(try chords(model, "Home") == ["alt+s"])
    }

    @Test("a released row ticked back to everyone asks again")
    func tickedBackAsks() throws {
        let model = try makeModel(work: [Self.mine])
        try replace(model, on: Self.mine.lua)
        try write(model, id(model), "alt+f")
        try model.setAllProfiles(.key, id(model).uuidString, true)
        let row = try #require(
            model.config.layers[0].bindings.first { $0.combo == "alt+f" }
        )
        #expect(model.keyRemovalReach(row)?.users.count == 3)
        try clear(model, .here)
        save(model)
        #expect(try chords(model, "Home") == ["alt+s"])
    }

    // MARK: - What the row that takes the key says

    private static let lost = ["Home": "print(1)", "Travel": "print(1)"]

    /// Answered "this profile", then the freed key goes to a new row,
    /// which is everyone's by default.
    @Test(
        "a new shared row names the key given up here",
        arguments: [true, false]
    )
    func freedKeyIsNamed(trashed: Bool) throws {
        let model = try makeModel()
        let old = try #require(model.config.layers[0].bindings.first)
        if trashed {
            model.recordKeyRemoval(old, .here)
            model.config.layers[0].bindings = []
        } else {
            try clear(model, .here)
        }
        let taker = add(model, "print(3)")
        try record(model, taker, "alt+s")
        #expect(model.keyReach(taker)?.evicted == Self.lost)
        model.setAllProfiles(.key, taker.uuidString, false)
        for name in ["Home", "Travel"] {
            model.setProfile(.key, taker.uuidString, name, false)
        }
        #expect(model.keyReach(taker)?.evicted.isEmpty == true)
        save(model)
        #expect(try chords(model, "Home") == ["alt+s"])
    }

    @Test("a key given up everywhere is not named again")
    func everywhereSaysNothing() throws {
        let model = try makeModel()
        try clear(model, .everywhere)
        let taker = add(model, "print(3)")
        try record(model, taker, "alt+s")
        #expect(model.keyReach(taker)?.evicted.isEmpty == true)
    }

    /// Replace names the action, not that the others lose it (#4392):
    /// Home leaves the taking row out, so it is left with neither.
    @Test("Replace onto a shared row names who loses the old one")
    func replaceOntoShared() throws {
        let model = try makeModel()
        let taker = add(model, "print(3)")
        try record(model, taker, "alt+d")
        save(model)
        var home = try model.core.profiles.read(name: "Home")
        home.layers = KeyLayerOverride(
            layers: [],
            removed: [KeyLayer.defaultName: ["alt+d"]]
        )
        try model.core.profiles.write(home)
        model.reload()
        try replace(model, on: "print(3)")
        let row = try id(model, "print(3)")
        #expect(model.keyReach(row)?.evicted == Self.lost)
        // The old action on another key everywhere loses nobody.
        try record(model, id(model), "alt+f")
        #expect(model.keyReach(row)?.evicted.isEmpty == true)
    }

    @Test("everywhere on a row back on its key clears every profile")
    func backThenEverywhere() throws {
        let model = try makeModel()
        try clear(model, .here)
        try record(model, id(model), "alt+s")
        try clear(model, .everywhere)
        save(model)
        #expect(try chords(model, "Work") == [""])
        #expect(try chords(model, "Home") == [""])
    }
}
