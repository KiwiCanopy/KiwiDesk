import Foundation
import Testing

@testable import KiwiDeskCore

/// When a shortcut a rename took off the page comes back without the
/// rename (#4441, ▸ Ruling): only while the row that kept its action
/// stands as the rename left it.
@Suite("a shortcut a rename took off the page (#4441)")
struct RenameRecordDroppedTests {
    private static func row(_ space: String, _ chord: String) -> KeyBinding {
        KeyBinding(
            combo: chord,
            lua: "KiwiDesk.focus_space(\"\(space)\")",
            kind: .navigation
        )
    }

    private let kept = Self.row("5", "ctrl+alt+5")
    private let gone = Self.row("Five", "ctrl+alt+f")
    private var page = GuiConfig()
    private var record = RenameRecord()

    /// Space 5 took the deleted Space Five's name in the layer Nav.
    init() throws {
        page.spaces = ["5", "6"]
        page.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: []),
            KeyLayer(name: "Nav", bindings: [kept, gone]),
        ]
        rename("5", "Five")
        try #require(page.layers[1].bindings.map(\.id) == [kept.id])
    }

    private mutating func rename(_ old: SpaceID, _ new: SpaceID) {
        var after = page
        let renamed = after.renameSpace(from: old, to: new)
        #expect(renamed)
        record.log(space: old, to: new, from: page, to: after)
        page = after
    }

    /// The chord it comes back on, nil where it stays off.
    private func back() -> String? {
        record.unrenaming(page).layers.flatMap(\.bindings)
            .first { $0.id == gone.id }?.combo
    }

    @Test("it comes back as it was, in its keeper's layer")
    mutating func comesBack() {
        page.layers[1].name = "Move"
        let was = record.unrenaming(page)
        #expect(was.layers[1].bindings == [kept, gone])
        #expect(was.layers[0].bindings.isEmpty)
    }

    /// The page showed one shortcut for the Space.
    @Test("it stays off once its keeper goes, changes or loses its key")
    mutating func needsItsKeeper() {
        let stands = page
        page.layers[1].bindings = []
        #expect(back() == nil)
        page = stands
        page.layers[1].bindings[0].lua = "quit()"
        #expect(back() == nil)
        page = stands
        page.layers[1].bindings[0].combo = ""
        #expect(back() == nil)
        page = stands
        #expect(back() == gone.combo)
    }

    @Test("a layer deleted and added again does not get it")
    mutating func newLayerOfTheName() {
        page.layers[1] = KeyLayer(
            name: "Nav",
            bindings: [Self.row("Five", "ctrl+alt+5")]
        )
        #expect(back() == nil)
    }

    @Test("a chord given to another shortcut stays that one's")
    mutating func chordTaken() {
        page.layers[1].bindings.append(
            // The same chord in another spelling.
            KeyBinding(combo: "alt+ctrl+f", lua: "quit()", kind: .custom)
        )
        #expect(back() == nil)
    }

    @Test("a row the page has again is no rename's")
    mutating func onThePageAgain() {
        page.layers[1].bindings.append(gone)
        record.prune(to: page)
        page.layers[1].bindings.removeLast()
        #expect(back() == nil)
    }

    /// Dropped on the Hyper key, and the base switched back since.
    @Test("it follows the shortcut base there and back")
    mutating func followsTheBase() {
        page.layers[1].bindings = [kept, gone]
        page.spaces = ["5"]
        record = RenameRecord()
        ShortcutBaseSwitch.apply(.hyper, to: &page)
        rename("5", "Five")
        let hyper = ShortcutBase.hyper.rebased(gone).combo
        #expect(hyper != gone.combo)
        #expect(back() == hyper)
        ShortcutBaseSwitch.apply(.standard, to: &page)
        let standard = back().flatMap(KeyCombo.parse)
        #expect(standard != nil && standard == KeyCombo.parse(gone.combo))
    }

    /// The first keeper is itself taken off, by the second rename.
    @Test("a chain of renames onto one name brings every row back")
    mutating func chain() {
        let six = Self.row("6", "ctrl+alt+6")
        page.layers[1].bindings.insert(six, at: 0)
        page.removeSpace("Five")
        rename("6", "Five")
        #expect(page.layers[1].bindings.map(\.id) == [six.id])
        #expect(
            Set(
                record.unrenaming(page).layers[1].bindings.map {
                    "\($0.combo) \($0.lua)"
                }
            ) == Set([six, kept, gone].map { "\($0.combo) \($0.lua)" })
        )
    }

    /// The keeper was set by hand; a rename of its new Space says
    /// nothing of the old one.
    @Test("a later rename does not bring back what an edit ended")
    mutating func endedByAnEdit() {
        page.layers[1].bindings[0].lua = Self.row("6", "").lua
        rename("6", "Six")
        #expect(back() == nil)
    }

    @Test("a moved rule's own text wins over one left at its key")
    mutating func moveOntoAnOldRecord() {
        let (mail, notes) = ("com.example.mail", "com.example.notes")
        page = GuiConfig()
        page.spaces = ["5", "6"]
        page.appRules = [mail: "5", notes: "6"]
        record = RenameRecord()
        rename("5", "Five")
        page.removeSpace("Five")
        rename("6", "Five")
        page.appRules = [mail: "Five"]
        record.move(.init(.appRule, notes), to: .init(.appRule, mail))
        #expect(record.unrenaming(page).appRules == [mail: "6"])
        // One with no record of its own leaves none behind either.
        record.move(
            .init(.appRule, "com.example.new"),
            to: .init(.appRule, mail)
        )
        #expect(record.ruleHalf.texts[.init(.appRule, mail)] == nil)
    }

    @Test("a lineup's shortcut a Lua binding keeps off the page comes back")
    mutating func lineupKeptByALuaBinding() {
        func focus(_ name: String) -> String {
            "KiwiDesk.focus_lineup(\"\(name)\")"
        }
        let bound = KeyBinding(
            combo: "ctrl+alt+l",
            lua: focus("Focus"),
            kind: .custom
        )
        let deep = KeyBinding(
            combo: "ctrl+alt+d",
            lua: focus("Deep"),
            kind: .navigation
        )
        page = GuiConfig()
        page.lineups = [
            Lineup(name: "Focus", count: 1, cells: [:])
        ].compactMap { $0 }
        page.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: [bound, deep])
        ]
        record = RenameRecord()
        var after = page
        let renamed = after.renameLineup(from: "Focus", to: "Deep")
        #expect(renamed)
        record.log(lineup: "Focus", to: "Deep", from: page, to: after)
        #expect(after.layers[0].bindings.map(\.id) == [bound.id])
        #expect(record.unrenaming(after).layers == page.layers)
    }

    /// An import put another key on the Space's action meanwhile.
    @Test("an action that has a shortcut again gets no second one")
    mutating func actionTaken() {
        page.layers[1].bindings.append(Self.row("Six", "ctrl+alt+9"))
        page.spaces.append("Six")
        #expect(back() == gone.combo)
        var acted = Self.row("Five", "ctrl+alt+9")
        acted.lua = gone.lua
        acted.kind = .custom
        page.layers[1].bindings[1] = acted
        record.keyHalf.texts[.init(acted)] = .init(
            was: gone.lua,
            now: gone.lua
        )
        #expect(back() == gone.combo)
        page.layers[1].bindings[1].kind = .navigation
        #expect(back() == nil)
    }
}
