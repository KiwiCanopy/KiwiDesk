import Testing

@testable import KiwiDeskCore

/// An action's further chords in the key table (#4312): what each
/// profile holds, and what a chord written for another action takes.
@Suite("Every chord of an action in the key table (#4312)")
struct RuleReachValuesTests {
    private typealias Table = RuleReachTable<String>

    private static let layer = KeyLayer.defaultName
    private let a = Table.keyID(layer: layer, lua: "a()")
    private let b = Table.keyID(layer: layer, lua: "b()")

    private func layers(_ rows: [(String, String)]) -> [KeyLayer] {
        [
            KeyLayer(
                name: Self.layer,
                bindings: rows.map { KeyBinding(combo: $0.0, lua: $0.1) }
            )
        ]
    }

    private var base: [KeyLayer] {
        layers([("alt+j", "a()"), ("alt+l", "a()")])
    }

    /// Own holds a third key, Less leaves the second shared one out.
    private var overrides: [String: KeyLayerOverride] {
        [
            "Own": KeyLayerOverride(layers: layers([("alt+h", "a()")])),
            "Less": KeyLayerOverride(removed: [Self.layer: ["alt+l"]]),
        ]
    }

    private var table: Table {
        .keyLayers(
            base: base,
            overrides: ["Work", "Own", "Less"].map { ($0, overrides[$0]) }
        )
    }

    /// The chords `profile` runs `lua` on once `table` is written.
    private func written(
        _ table: Table,
        _ profile: String?,
        _ lua: String
    ) -> [String] {
        let templates = [
            a: KeyBinding(lua: "a()"), b: KeyBinding(lua: "b()"),
        ]
        let shared = table.keyLayerBase(original: base, templates: templates)
        let own = profile.flatMap {
            table.keyLayerOverride(
                for: $0,
                original: overrides[$0],
                newBase: shared,
                templates: templates
            )
        }
        return (own?.resolved(onto: shared) ?? shared).flatMap(\.bindings)
            .filter { $0.lua == lua }.map(\.combo)
    }

    @Test("each profile's chords are all listed, the filed one first")
    func values() {
        let table = table
        #expect(table.baseValues(a) == ["alt+j", "alt+l"])
        #expect(table.values(a, for: "Work") == ["alt+j", "alt+l"])
        #expect(table.values(a, for: "Own") == ["alt+j", "alt+l", "alt+h"])
        #expect(table.values(a, for: "Less") == ["alt+j"])
        #expect(table.values(a, for: "No such") == ["alt+j", "alt+l"])
        #expect(table.values(b, for: "Work").isEmpty)
    }

    @Test("the index finds a rival by any of its chords, as the scan does")
    func rivals() {
        let table = table
        let index = KeyRivals(table)
        let holders = [
            "alt+j": ["Work", "Own", "Less"], "alt+l": ["Work", "Own"],
            "alt+h": ["Own"],
        ]
        for (combo, names) in holders {
            for profile in table.profiles {
                let found = index.rival(of: b, for: profile, combo: combo)
                #expect(
                    found == (names.contains(profile) ? a : nil),
                    "\(combo) \(profile)"
                )
                #expect(
                    found == table.rival(of: b, for: profile, combo: combo)
                )
            }
        }
    }

    @Test("a shared chord taken leaves the action its other shared one")
    func sharedFirstTaken() {
        var table = table
        table.applyKey(
            b,
            value: "alt+j",
            reach: .shared(joining: []),
            editing: "Work"
        )
        #expect(written(table, nil, "a()") == ["alt+l"])
        #expect(written(table, nil, "b()") == ["alt+j"])
        #expect(written(table, "Own", "a()") == ["alt+l", "alt+h"])
        #expect(written(table, "Own", "b()") == ["alt+j"])
        // Less had left the other one out, and gains none.
        #expect(written(table, "Less", "a()").isEmpty)
        #expect(written(table, "Less", "b()") == ["alt+j"])
    }

    @Test("the second shared chord taken leaves the first")
    func sharedSecondTaken() {
        var table = table
        table.applyKey(
            b,
            value: "alt+l",
            reach: .shared(joining: []),
            editing: "Work"
        )
        #expect(written(table, nil, "a()") == ["alt+j"])
        #expect(written(table, nil, "b()") == ["alt+l"])
        #expect(written(table, "Own", "a()") == ["alt+j", "alt+h"])
        #expect(written(table, "Own", "b()") == ["alt+l"])
    }

    @Test(
        "a ticked profile gives up that chord alone",
        arguments: [
            ("alt+j", ["alt+l", "alt+h"]), ("alt+l", ["alt+j", "alt+h"]),
            ("alt+h", ["alt+j", "alt+l"]),
        ]
    )
    func tickedGivesUpOne(_ combo: String, _ left: [String]) {
        var table = table
        table.applyKey(
            b,
            value: combo,
            reach: .listed(["Work", "Own"]),
            editing: "Work"
        )
        #expect(Set(written(table, "Own", "a()")) == Set(left))
        #expect(written(table, "Own", "b()") == [combo])
        #expect(written(table, nil, "a()") == ["alt+j", "alt+l"])
        #expect(written(table, "Less", "a()") == ["alt+j"])
    }

    @Test("a shared chord moving off a second key is followed again")
    func leftOutEndsWithTheRival() {
        var table = table
        table.applyKey(
            b,
            value: "alt+h",
            reach: .shared(joining: []),
            editing: "Work"
        )
        #expect(table.leftOut(b) == ["Own"])
        table.applyKey(
            b,
            value: "alt+k",
            reach: .shared(joining: []),
            editing: "Work"
        )
        #expect(table.leftOut(b).isEmpty)
        #expect(table.values(a, for: "Own").contains("alt+h"))
    }

    /// Less gives its own ⌥K up, so its file is written again.
    @Test("a profile written again keeps leaving a second shared key out")
    func writtenAgainKeepsItsMark() throws {
        let less = KeyLayerOverride(
            layers: layers([("alt+k", "b()")]),
            removed: [Self.layer: ["alt+l"]]
        )
        var table = Table.keyLayers(
            base: base,
            overrides: [("Work", nil), ("Less", less)]
        )
        table.applyKey(
            a,
            value: "alt+k",
            reach: .shared(joining: ["Less"]),
            editing: "Work"
        )
        #expect(table.touched["Less"]?.contains(a) == true)
        let templates = [
            a: KeyBinding(lua: "a()"), b: KeyBinding(lua: "b()"),
        ]
        let shared = table.keyLayerBase(original: base, templates: templates)
        let own = try #require(
            table.keyLayerOverride(
                for: "Less",
                original: less,
                newBase: shared,
                templates: templates
            )
        )
        let rows = own.resolved(onto: shared).flatMap(\.bindings)
        #expect(rows.map(\.combo) == ["alt+k"])
        #expect(rows.map(\.lua) == ["a()"])
    }

    /// `a` sorts first, so its takeover would file `b`'s other chord
    /// before `b`'s own write is in.
    @Test("two actions swapping chords keep a third one", arguments: [0, 1])
    func swapKeepsTheOther(_ first: Int) {
        let stored = layers([
            ("alt+j", "a()"), ("alt+k", "b()"), ("alt+m", "b()"),
        ])
        var table = Table.keyLayers(
            base: stored,
            overrides: [("Work", nil), ("Home", nil)]
        )
        let writes = [
            KeyWrite(key: a, value: "alt+k", reach: .shared(joining: [])),
            KeyWrite(key: b, value: "alt+j", reach: .shared(joining: [])),
        ]
        table.applyKeys(
            [writes[first], writes[1 - first]],
            editing: "Home"
        )
        #expect(table.values(a, for: "Work") == ["alt+k"])
        #expect(table.values(b, for: "Work") == ["alt+j", "alt+m"])
        #expect(table.baseValues(b) == ["alt+j", "alt+m"])
    }
}
