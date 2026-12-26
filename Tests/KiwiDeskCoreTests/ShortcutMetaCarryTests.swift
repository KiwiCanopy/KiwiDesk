import Foundation
import Testing

@testable import KiwiDeskCore

/// What a binding says of itself (#2544) has one home and travels
/// with the row: `KeyBinding.meta` holds the three fields whole, and
/// every comparison, re-import, profile diff and live re-derivation
/// carries a change to them alone.
@Suite("A binding's description travels with it (#2544)", .serialized)
@MainActor
struct ShortcutMetaCarryTests {
    private func loaded(_ lua: String) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-carry-\(UUID().uuidString)")
        )
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        try lua.write(to: core.configURL, atomically: true, encoding: .utf8)
        core.loadConfig()
        return core
    }

    private func symbolIssues(_ core: KiwiCore) -> [ConfigIssue] {
        core.configIssues.filter {
            if case .unknownShortcutSymbol = $0.kind { return true }
            return false
        }
    }

    /// A field added to `KeyBinding` is either one of its own or
    /// joins `KeyBindingMeta`, so no comparison can skip it.
    @Test("KeyBindingMeta is exactly the fields beyond the row's own")
    func metaIsTheOneHome() {
        // A sequence's `steps` is structure, never meta (#1871).
        let own: Set = ["id", "combo", "lua", "kind", "label", "steps"]
        #expect(
            fieldNames(KeyBinding()).subtracting(own)
                == fieldNames(KeyBindingMeta())
        )
        var row = KeyBinding()
        let meta = KeyBindingMeta(desc: "D", group: "G", symbol: "star")
        row.meta = meta
        #expect(row.meta == meta)
        #expect(row.desc == "D" && row.group == "G" && row.symbol == "star")
    }

    /// Each field alone, by reflection: one a new field's author
    /// forgets keeps the page's words here.
    @Test("Restoring takes back every word the page did not change")
    func restoringCoversEveryField() throws {
        func meta(_ mark: String) throws -> KeyBindingMeta {
            var object = ["combo": "c", "lua": "l"]
            for field in fieldNames(KeyBindingMeta()) {
                object[field] = mark + field
            }
            return try JSONDecoder().decode(
                KeyBinding.self,
                from: try JSONSerialization.data(withJSONObject: object)
            ).meta
        }
        let (old, seen, typed) = try (meta("o"), meta("s"), meta("t"))
        let kept = seen.restoring(old, whereUnchangedFrom: seen)
        #expect(fieldValues(kept) == fieldValues(old))
        let changed = typed.restoring(old, whereUnchangedFrom: seen)
        #expect(fieldValues(changed) == fieldValues(typed))
    }

    /// Reflection-driven round trip: every meta field is read from a
    /// Lua option table and decodes onto `KeyBinding` under its own
    /// name, reads back through the getter, survives the setter, the
    /// encoder and `shortcut.list` — so a field one mirror forgets
    /// reds here rather than slipping past `==`.
    @Test("Every meta field round-trips through KeyBinding.meta")
    func metaRoundTrips() throws {
        let fields = fieldNames(KeyBindingMeta())
        #expect(!fields.isEmpty)
        var object: [String: String] = ["combo": "c", "lua": "l"]
        for field in fields { object[field] = field }
        let row = try JSONDecoder().decode(
            KeyBinding.self,
            from: try JSONSerialization.data(withJSONObject: object)
        )
        let read = fieldValues(row.meta)
        let lua = fieldValues(
            KeyBindingMeta(
                options: Dictionary(
                    uniqueKeysWithValues: fields.map { ($0, .string($0)) }
                )
            )
        )
        let reencoded = try JSONDecoder().decode(
            KeyBinding.self,
            from: try JSONEncoder().encode(row)
        )
        var copied = KeyBinding()
        copied.meta = row.meta
        guard case .object(let body) = KiwiCore.shortcutEntry(copied) else {
            Issue.record("shortcut.list entry is no object")
            return
        }
        for field in fields {
            #expect(read[field] == field, "getter drops \(field)")
            #expect(lua[field] == field, "Lua option drops \(field)")
            #expect(
                fieldValues(reencoded.meta)[field] == field,
                "encoder drops \(field)"
            )
            #expect(
                fieldValues(copied.meta)[field] == field,
                "setter drops \(field)"
            )
            #expect(body[field] == .string(field), "list drops \(field)")
        }
    }

    @Test("A change to one field alone is a different binding")
    func eachFieldCounts() {
        let base = KeyBinding(combo: "alt+h", lua: "x()")
        let fields = fieldNames(KeyBindingMeta())
        #expect(!fields.isEmpty)
        for field in fields {
            var changed = base
            changed.meta = KeyBindingMeta(options: [field: .string("new")])
            #expect(changed != base)
            let layers = { (row: KeyBinding) in
                [KeyLayer(name: KeyLayer.defaultName, bindings: [row])]
            }
            #expect(
                !RuleReachTable<String>.sameShortcuts(
                    layers(base),
                    layers(changed)
                )
            )
        }
    }

    @Test("Re-import refreshes the fields and clears dropped ones")
    func reimportCarriesMeta() {
        var config = GuiConfig()
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "alt+h",
                        lua: "x()",
                        desc: "Old",
                        group: "Mine",
                        symbol: "star"
                    )
                ]
            )
        ]
        KeybindingMerge.merge(
            recovered: [
                KeyLayer(
                    name: KeyLayer.defaultName,
                    bindings: [
                        KeyBinding(combo: "alt+h", lua: "x()", desc: "New")
                    ]
                )
            ],
            into: &config
        )
        let row = config.layers[0].bindings
        #expect(row.count == 1)
        #expect(row.first?.meta == KeyBindingMeta(desc: "New"))
    }

    @Test("A profile row that only re-describes the base row is kept")
    func profileKeepsMetaOnlyRow() throws {
        let base = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(combo: "alt+h", lua: "x()")]
            )
        ]
        var edited = base
        edited[0].bindings[0].desc = "Mine"
        let diff = try #require(
            KeyLayerOverride.diff(base: base, edited: edited)
        )
        #expect(diff.layers.first?.bindings.first?.desc == "Mine")
        #expect(KeyLayerOverride.diff(base: base, edited: base) == nil)
    }

    @Test("Binding a chord again without options clears what it said")
    func rebindClearsMeta() throws {
        let core = try loaded(
            """
            KiwiDesk.bind("alt+h", function() KiwiDesk.focus("left") end,
              { desc = "Left", group = "Mine", symbol = "star" })
            KiwiDesk.bind("alt+h", function() KiwiDesk.focus("left") end)
            """
        )
        let snapshot = try #require(core.liveKeybindingSnapshot())
        let row = try #require(
            snapshot.keyLayers.first?.bindings.first {
                $0.combo == "option+h"
            }
        )
        #expect(row.meta == .none)
    }

    /// The groups and the symbol issue read the chords whose body
    /// was not read back as well as the rows that were.
    @Test("Unread chords reach list_groups and the symbol issue")
    func unreadChordsAreRead() throws {
        let core = try loaded(
            """
            local function follow() KiwiDesk.focus("left") end
            KiwiDesk.bind("alt+f", follow,
              { group = "Hidden", symbol = "kiwidesk.no.such.symbol" })
            """
        )
        #expect(core.customShortcutGroups() == ["Hidden"])
        #expect(
            symbolIssues(core).map(\.kind) == [
                .unknownShortcutSymbol(
                    layer: KeyLayer.defaultName,
                    chord: "option+f",
                    symbol: "kiwidesk.no.such.symbol"
                )
            ]
        )
    }

    @Test("One chord in two key modes is two issues")
    func issuePerLayer() throws {
        let core = try loaded(
            """
            KiwiDesk.bind("h", function() KiwiDesk.focus("left") end,
              { symbol = "kiwidesk.no.such.symbol" })
            KiwiDesk.define_layer("resize", {
              ["h"] = { fn = function() KiwiDesk.focus("left") end,
                        symbol = "kiwidesk.no.such.symbol" },
            })
            """
        )
        let issues = symbolIssues(core)
        #expect(issues.count == 2)
        #expect(Set(issues.map(\.id)).count == 2)
    }

    /// The issue is derived, so a republish that hands in only the
    /// load's own issues must keep it.
    @Test("The issue survives a derived-issue republish")
    func issueSurvivesRepublish() throws {
        let core = try loaded(
            """
            KiwiDesk.bind("alt+h", function() KiwiDesk.focus("left") end,
              { symbol = "kiwidesk.no.such.symbol" })
            """
        )
        #expect(symbolIssues(core).count == 1)
        core.syncDerivedIssues()
        core.setConfigIssues([])
        #expect(symbolIssues(core).count == 1)
    }
}
