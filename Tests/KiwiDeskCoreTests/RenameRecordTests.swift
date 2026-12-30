import Foundation
import Testing

@testable import KiwiDeskCore

/// How the draft tells an entry a rename changed from one set by hand
/// (#4441, ▸ Ruling): by the entry's own record, never by its name.
@Suite("what a rename wrote into each entry (#4441)")
struct RenameRecordTests {
    private static let app = "com.example.notes"
    private static let place = RenameRecord.Place(.appRule, app)

    private static func focus(_ space: String) -> String {
        "KiwiDesk.focus_space(\"\(space)\")"
    }

    private static func row(
        _ space: String,
        _ chord: String = "ctrl+alt+5"
    ) -> KeyBinding {
        KeyBinding(combo: chord, lua: focus(space), kind: .navigation)
    }

    /// A draft page and its record, renamed as Settings does.
    private struct Page {
        var config = GuiConfig()
        var record = RenameRecord()

        init(_ spaces: [SpaceID], rows: [KeyBinding] = []) {
            config.spaces = spaces
            config.layers = [
                KeyLayer(name: KeyLayer.defaultName, bindings: rows)
            ]
        }

        var rows: [KeyBinding] {
            get { config.layers[0].bindings }
            set { config.layers[0].bindings = newValue }
        }

        mutating func rename(_ old: SpaceID, _ new: SpaceID) {
            var after = config
            let renamed = after.renameSpace(from: old, to: new)
            #expect(renamed)
            record.log(space: old, to: new, from: config, to: after)
            config = after
        }

        /// The page as its edits alone would have left it.
        func edits(_ base: ShortcutBase? = nil) -> GuiConfig {
            var page = config
            if let base { ShortcutBaseSwitch.apply(base, to: &page) }
            return record.unrenaming(page)
        }
    }

    @Test("renamed twice, there and back, and traded")
    func chains() {
        var page = Page(
            ["5", "6"],
            rows: [Self.row("5"), Self.row("6", "a")]
        )
        page.config.appRules = [Self.app: "5"]
        page.rename("5", "Five")
        page.rename("Five", "V")
        #expect(page.edits().appRules == [Self.app: "5"])
        #expect(page.edits().layers[0].bindings[0].lua == Self.focus("5"))
        page.rename("V", "T")
        page.rename("6", "5")
        page.rename("T", "6")
        #expect(page.config.appRules == [Self.app: "6"])
        let was = page.edits()
        #expect(was.appRules == [Self.app: "5"])
        #expect(
            was.layers[0].bindings.map(\.lua)
                == [Self.focus("5"), Self.focus("6")]
        )
        page.rename("6", "T")
        page.rename("5", "6")
        page.rename("T", "5")
        #expect(page.record.unrenamed("5" as SpaceID, at: Self.place) == "5")
    }

    @Test("a text set by hand means the Space that has the name now")
    func setByHand() {
        var page = Page(["5", "6"])
        page.config.appRules = [Self.app: "5"]
        page.rename("5", "Five")
        page.rename("6", "5")
        page.config.appRules[Self.app] = "5"
        page.config.appRules["com.example.new"] = "Five"
        #expect(
            page.edits().appRules == [Self.app: "6", "com.example.new": "5"]
        )
    }

    @Test("an undo between two renames leaves the entry its first name")
    func undoneBetween() {
        var page = Page(["5"])
        page.config.appRules = [Self.app: "5"]
        let opened = page.config
        page.rename("5", "Five")
        page.config = opened
        page.rename("5", "Six")
        #expect(page.edits().appRules == [Self.app: "5"])
    }

    @Test("two Spaces onto one name keep each entry's own")
    func ontoOneName() {
        var page = Page(
            ["5", "6"],
            rows: [Self.row("5"), Self.row("6", "ctrl+alt+6")]
        )
        page.config.appRules = [Self.app: "5", "com.example.six": "6"]
        page.rename("5", "Five")
        page.config.removeSpace("Five")
        page.rename("6", "Five")
        #expect(page.rows.count == 1)
        let was = page.edits()
        #expect(was.appRules == [Self.app: "5", "com.example.six": "6"])
        #expect(
            Set(was.layers[0].bindings.map { "\($0.combo) \($0.lua)" })
                == [
                    "ctrl+alt+5 \(Self.focus("5"))",
                    "ctrl+alt+6 \(Self.focus("6"))",
                ]
        )
    }

    @Test("a row left without a key does not come back")
    func givenUpRow() {
        var page = Page(
            ["5"],
            rows: [Self.row("5"), Self.row("Five", "")]
        )
        page.rename("5", "Five")
        #expect(page.rows.count == 1)
        #expect(page.edits().layers[0].bindings.count == 1)
    }

    @Test("a row the rename took follows a new shortcut base")
    func droppedRowMoves() throws {
        let gone = Self.row("Five", "ctrl+alt+f")
        var page = Page(["5"], rows: [Self.row("5"), gone])
        page.rename("5", "Five")
        #expect(page.rows.count == 1)
        let back = try #require(
            page.edits(.hyper).layers[0].bindings.first { $0.id == gone.id }
        )
        #expect(back.combo == ShortcutBase.hyper.rebased(gone).combo)
        #expect(back.combo != gone.combo)
    }

    /// The hand edit of one end leaves the other the rename's.
    @Test("a key sequence is told key by key")
    func sequence() throws {
        let tree = KeyBinding(
            combo: "ctrl+alt+g",
            kind: .sequence,
            steps: [Self.row("5", "a"), Self.row("5", "b")]
        )
        var page = Page(["5"], rows: [tree])
        page.rename("5", "Five")
        page.rows[0].steps?[1].lua = "quit()"
        page.rows[0].steps?.reverse()
        page.rows[0].steps?.append(Self.row("Five", "c"))
        let was = page.edits().layers[0].bindings[0]
        #expect(
            was.endKeys.map(\.binding.lua)
                == ["quit()", Self.focus("5"), Self.focus("5")]
        )
        let reach = RenameReach(
            page.record,
            editing: "Work",
            spaceHolders: ["5": ["Home"]],
            lineupHolders: [:]
        )
        #expect(reach.keeping(tree, as: page.rows[0]) == ["Home"])
    }

    @Test("a split gesture is told direction by direction")
    func split() {
        func arm(_ space: String) -> LuaAction {
            LuaAction(lua: Self.focus(space), kind: .custom)
        }
        let key = GestureKey(.rightClick, [.control])
        let had = GestureAction.split(
            GestureSplit(arms: [.left: arm("5"), .right: arm("5")])
        )
        var page = Page(["5"])
        page.config.gesture[KeyLayer.defaultName][key] = .bound(had)
        page.rename("5", "Five")
        let edited = GestureAction.split(
            GestureSplit(arms: [
                .left: arm("Five"),
                .right: LuaAction(lua: "quit()", kind: .custom),
            ])
        )
        page.config.gesture[KeyLayer.defaultName][key] = .bound(edited)
        let was = page.edits().gesture[KeyLayer.defaultName][key]
        #expect(was?.action?.luaBodies == [Self.focus("5"), "quit()"])
        let spelling = LayerGestureKey(KeyLayer.defaultName, key).spelling
        let reach = RenameReach(
            page.record,
            editing: "Work",
            spaceHolders: ["5": ["Home"]],
            lineupHolders: [:]
        )
        let shared = RuleReach.shared(joining: [])
        #expect(
            reach.reach(shared, of: had, as: edited, at: spelling)
                == .listed(["Work"])
        )
        #expect(!reach.explains(had, edited, at: spelling))
    }

    @Test("a lineup's shortcut takes its old label back")
    func lineupLabel() {
        var row = KeyBinding(combo: "a", lua: LineupLuaArg.focus("Focus"))
        row.label = LineupLuaArg.label("Focus")
        var before = GuiConfig()
        before.lineups = [
            Lineup(name: "Focus", count: 1, cells: [:])
        ].compactMap { $0 }
        before.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: [row])
        ]
        var after = before
        let renamed = after.renameLineup(from: "Focus", to: "Deep")
        #expect(renamed)
        var record = RenameRecord()
        record.log(lineup: "Focus", to: "Deep", from: before, to: after)
        let back = record.unrenamed(after.layers[0].bindings[0])
        #expect(back == row)
    }

    @Test("a new profile gets the name for an entry the page hides")
    func hiddenEntry() {
        var page = Page(["5"])
        page.rename("5", "Five")
        let entries = RenamedEntries(
            page: page.config,
            was: page.edits(),
            record: page.record
        )
        var desk = KeyDesk(
            base: KeyDesk.layers([("ctrl+alt+5", Self.focus("5"))]),
            overrides: [("Work", nil), ("Copy", nil)],
            names: [:]
        ).snapshot
        desk.appRules.base = [Self.app: "5"]
        desk.give(entries, to: "Copy")
        #expect(desk.appRules.resolved(Self.app, for: "Copy") == "Five")
        #expect(desk.appRules.resolved(Self.app, for: "Work") == "5")
        #expect(
            desk.keyLayers.rows(for: "Copy").map(\.binding.lua)
                == [Self.focus("Five")]
        )
        #expect(
            desk.keyLayers.rows(for: "Work").map(\.binding.lua)
                == [Self.focus("5")]
        )
    }
}
