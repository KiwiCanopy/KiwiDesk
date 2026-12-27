import Foundation
import Testing

@testable import KiwiDeskCore

/// What the shortcut table answers about its rows, and what a shared
/// seed takes from the others (#3248, #4312).
@Suite("The shortcut row table (#4312)")
struct KeyRowTableTests {
    private static let layer = KeyLayer.defaultName
    private let a = RuleReachTable<String>.keyID(layer: layer, lua: "a()")
    private let b = RuleReachTable<String>.keyID(layer: layer, lua: "b()")

    private func table(
        _ base: [(chord: String, lua: String)],
        _ home: [(chord: String, lua: String)] = [],
        removed: [String] = []
    ) -> KeyRowTable {
        KeyRowTable(
            base: KeyDesk.layers(base),
            overrides: [
                ("Work", nil),
                (
                    "Home",
                    KeyLayerOverride(
                        layers: home.isEmpty ? [] : KeyDesk.layers(home),
                        removed: [Self.layer: removed]
                    )
                ),
                ("Travel", nil),
            ]
        )
    }

    @Test("every value of an action is listed, in the file's order")
    func values() {
        let table = table(
            [("alt+j", "a()"), ("alt+l", "a()")],
            [("alt+h", "a()")],
            removed: ["alt+l", "alt+z"]
        )
        #expect(table.sharedValues(a) == ["alt+j", "alt+l"])
        #expect(table.values(a, for: "Work") == ["alt+j", "alt+l"])
        #expect(table.values(a, for: "Home") == ["alt+j", "alt+h"])
        #expect(table.values(a, for: "No such") == ["alt+j", "alt+l"])
        #expect(table.values(b, for: "Work").isEmpty)
        #expect(table.allKeys == [a])
    }

    @Test("the index finds a rival on any chord, in its layer alone")
    func rivals() {
        var table = table(
            [("alt+j", "a()"), ("alt+l", "a()")],
            [("alt+h", "a()")],
            removed: ["alt+l"]
        )
        table.shared.append(
            KeyRow(
                layer: "Gaming",
                binding: KeyBinding(combo: "alt+x", lua: "a()")
            )
        )
        let index = KeyRowIndex(table)
        let holders = [
            "alt+j": ["Work", "Home", "Travel"],
            "alt+l": ["Work", "Travel"], "alt+h": ["Home"], "alt+x": [],
        ]
        for (chord, names) in holders {
            let other = KeyRow(
                layer: Self.layer,
                binding: KeyBinding(combo: chord, lua: "b()")
            )
            var same = other
            same.binding.lua = "a()"
            for profile in table.profiles {
                #expect(
                    index.rival(of: other, for: profile)?.key
                        == (names.contains(profile) ? a : nil),
                    "\(chord) \(profile)"
                )
                #expect(index.rival(of: same, for: profile) == nil)
            }
        }
    }

    // MARK: What a restore for everyone takes

    @Test("a row of Home's own on the seed's chord is lost")
    func ownRowOnTheChord() {
        let table = table([("alt+j", "a()")], [("alt+h", "b()")])
        #expect(
            table.lostSharing([a: "alt+h"], editing: "Work") == ["Home": 1]
        )
        #expect(table.lostSharing([a: "alt+h"], editing: "Home").isEmpty)
    }

    /// A row Home already leaves out resolves nothing, so nothing is
    /// lost there.
    @Test("a shared row counts once for each that has it")
    func sharedRowCountsPerFollower() {
        let table = table(
            [("alt+j", "a()"), ("alt+h", "b()")],
            removed: ["alt+h"]
        )
        #expect(
            table.lostSharing([a: "alt+h"], editing: "Work") == ["Travel": 1]
        )
    }

    /// Home keeps ⌥K, so the action still resolves: the chord is
    /// counted, not the action.
    @Test("one of an action's two chords counts", arguments: [true, false])
    func oneOfTwoChordsCounts(_ isFirst: Bool) {
        let rows = [("alt+h", "b()"), ("alt+k", "b()")]
        let table = table(
            [("alt+j", "a()")],
            isFirst ? rows : rows.reversed()
        )
        #expect(
            table.lostSharing([a: "alt+h"], editing: "Work") == ["Home": 1]
        )
    }

    @Test("a profile is away where the seed is none of its chords")
    func profilesAway() {
        let table = table(
            [("alt+j", "a()"), ("alt+l", "a()")],
            removed: ["alt+l"]
        )
        #expect(
            table.profilesAway(from: [a: "alt+l"], editing: "Work") == ["Home"]
        )
        #expect(
            table.profilesAway(from: [a: "alt+j"], editing: "Work").isEmpty
        )
    }

    /// `sameShortcuts` decides whether gui.json is written and hotkeys
    /// re-register; a field added to either type must be ruled into
    /// what it compares or what it ignores.
    @Test("sameShortcuts rules on every stored field")
    func sameShortcutsFieldParity() {
        let binding = Set(
            Mirror(reflecting: KeyBinding()).children.compactMap(\.label)
        )
        #expect(
            binding == [
                "id", "combo", "lua", "kind", "label", "desc", "group",
                "symbol",
                // Compared whole with a sequence's name (#1871,
                // `KeySequenceReaderTests` ▸ `shapeSeesSteps`).
                "steps",
            ]
        )
        let layer = Set(
            Mirror(reflecting: KeyLayer(name: "x")).children.compactMap(
                \.label
            )
        )
        #expect(layer == ["name", "icon", "bindings"])
    }

    @Test("two profiles' own keys trade places in both")
    func twinsTradePlaces() {
        let both = [("alt+j", "a()"), ("alt+l", "b()"), ("alt+k", "a()")]
        var desk = KeyDesk(
            base: [KeyLayer(name: KeyLayer.defaultName)],
            overrides: [
                ("Work", KeyLayerOverride(layers: KeyDesk.layers(both))),
                ("Home", KeyLayerOverride(layers: KeyDesk.layers(both))),
            ]
        )
        var page = desk.page("Home")
        let next = ["alt+j": "alt+k", "alt+k": "alt+m"]
        for row in page.layers[0].bindings {
            page.edit(row.id) { $0.combo = next[$0.combo] ?? $0.combo }
        }
        desk.save(page)
        #expect(desk.runs("Work") == desk.runs("Home"))
        #expect(Set(desk.chords("a()", "Work")) == ["alt+k", "alt+m"])
    }

    @Test("a tick makes an equal own key follow the shared one")
    func tickOfAnEqualKey() throws {
        var desk = KeyDesk(
            base: KeyDesk.layers([("alt+j", "a()")]),
            overrides: [
                ("Work", nil),
                (
                    "Home",
                    KeyLayerOverride(
                        layers: KeyDesk.layers([("alt+j", "a()")]),
                        removed: [KeyLayer.defaultName: ["alt+j"]]
                    )
                ),
            ]
        )
        var page = desk.page("Work")
        page.picks[try #require(page.id("a()", "alt+j"))] =
            .shared(joining: ["Home"])
        desk.save(page)
        page = desk.page("Work")
        page.edit(try #require(page.id("a()", "alt+j"))) {
            $0.combo = "alt+m"
        }
        desk.save(page)
        #expect(desk.chords("a()", "Home") == ["alt+m"])
    }
}
