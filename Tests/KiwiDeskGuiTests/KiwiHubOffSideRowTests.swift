import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// What the other Settings pages say of a side the KiwiHub page
/// turned off (#4166): its rows stay, dimmed, and no row answers for
/// the chord it gave back.
@Suite("KiwiHub off-side rows (#4166)")
@MainActor
struct KiwiHubOffSideRowTests {
    private func makeModel() -> SettingsModel {
        LocalizationManager.shared.select("en")
        let model = makeTestModel(core: makeTestCore())
        model.guiManaged = true
        return model
    }

    private func squashed(_ path: String, _ declaration: String) throws
        -> String
    {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings/" + path)
        let text = try SourceScan.strippedSource(at: url)
        let body = try #require(
            SourceScan.declarationBody(after: declaration, in: text)
        )
        return body.split(whereSeparator: \.isWhitespace).joined()
    }

    /// The chord macOS answers is no conflict while the side is off,
    /// and a clash with another row still is.
    @Test("an off side's chord is macOS's, yet still reserved")
    func conflicts() {
        let model = makeModel()
        // ⌘M minimizes, and no setting switches it off.
        let opener = KeyBinding(
            combo: "command+m",
            lua: KiwiHubSide.view.lua
        )
        let other = KeyBinding(
            combo: "command+m",
            lua: "KiwiDesk.toggle_floating()"
        )
        func reads(_ rows: [KeyBinding]) -> Bool {
            model.conflictReading(for: opener, in: rows, system: .unread)
                != nil
        }
        func set(_ rows: [KeyBinding]) {
            model.config.layers = [
                KeyLayer(name: KeyLayer.defaultName, bindings: rows)
            ]
        }
        set([opener])
        #expect(model.actionableConflicts().count == 1)
        #expect(reads([opener]))
        model.setKiwiHubSide(.view, on: false)
        #expect(model.actionableConflicts().isEmpty)
        #expect(!reads([opener]))
        model.noteRecordedCombo(opener, in: [opener])
        #expect(model.keybindingWarning == nil)
        set([opener, other])
        // Both rows say it, the off side's own among them.
        #expect(reads([opener, other]))
        #expect(model.actionableConflicts().count == 2)
        model.noteRecordedCombo(opener, in: [opener, other])
        #expect(model.keybindingWarning != nil)
    }

    /// Recording the chord an off side gave back pops no banner for
    /// a clash it has no part in.
    @Test("an off side's chord opens no banner for another clash")
    func bannerStaysShut() {
        let model = makeModel()
        let opener = KeyBinding(
            combo: "command+m",
            lua: KiwiHubSide.view.lua
        )
        let rows = [
            opener, KeyBinding(combo: "alt+x", lua: "a()", desc: "A"),
            KeyBinding(combo: "alt+x", lua: "b()", desc: "B"),
        ]
        model.config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: rows)
        ]
        model.setKiwiHubSide(.view, on: false)
        #expect(!model.actionableConflicts().isEmpty)
        model.keybindingWarning = nil
        model.noteRecordedCombo(opener, in: rows)
        #expect(model.keybindingWarning == nil)
        model.setKiwiHubSide(.view, on: true)
        model.noteRecordedCombo(opener, in: rows)
        #expect(model.keybindingWarning != nil)
    }

    @Test("a Lua row is judged by its text as the well opened")
    func luaRow() throws {
        let model = makeModel()
        let opener = KiwiHubSide.view.lua
        let row = KeyBinding(combo: "", lua: opener, kind: .custom)
        model.config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: [row])
        ]
        #expect(model.luaRowSideOffHint(row) == nil)
        model.setKiwiHubSide(.view, on: false)
        #expect(model.luaRowSideOffHint(row) == ShortcutGap.sideOff.hint)
        model.nav.openRow = .lua(
            OpenLuaWell(id: row.id, lua: "a()", group: "")
        )
        #expect(model.luaRowSideOffHint(row) == nil)
        model.nav.openRow = .lua(
            OpenLuaWell(id: UUID(), lua: "a()", group: "")
        )
        #expect(model.luaRowSideOffHint(row) == ShortcutGap.sideOff.hint)
    }

    /// The dim stops at the line: a refused chord and a caption stay
    /// in full ink.
    @Test("a row dims its line alone")
    func dimStopsAtTheLine() throws {
        let row = try squashed(
            "Components/Keybindings/Recorder/ShortcutKeyRow.swift",
            "var body: some View"
        )
        #expect(
            row.contains(
                "$captions).keybindingRowStyle(unavailable:unavailable)under"
            )
        )
        #expect(row.occurrences(of: "keybindingRowStyle(") == 1)
        let nav = try squashed(
            "Components/Keybindings/KeybindingNavRow.swift",
            "struct NavRow: View, Equatable"
        )
        #expect(nav.contains("ShortcutKeyRow(unavailable:drawn.unavailable)"))
    }

    /// Told apart by side, a row an off side's opener narrowed runs
    /// from both sides again, and that opener from none.
    @Test("an off side's opener narrows no row")
    func narrowing() {
        let model = makeModel()
        model.setAppWide { $0.modifierSides = true }
        let either = KeyBinding(combo: "cmd+cmd", lua: "a()", desc: "A")
        let opener = KeyBinding(
            combo: "lcmd+lcmd",
            lua: KiwiHubSide.view.lua
        )
        let whole = KeyBinding(combo: "cmd+cmd", lua: KiwiHubSide.view.lua)
        let left = KeyBinding(combo: "lcmd+lcmd", lua: "b()", desc: "B")
        func narrows(_ row: KeyBinding, by other: KeyBinding) -> Bool {
            model.sideNarrowing(for: row, in: [row, other]) != nil
        }
        #expect(narrows(either, by: opener))
        #expect(narrows(whole, by: left))
        model.setKiwiHubSide(.view, on: false)
        #expect(!narrows(either, by: opener))
        #expect(!narrows(whole, by: left))
        #expect(narrows(either, by: left))
    }

    @Test("an off side's openers alone are marked, the caption silent")
    func marking() {
        let model = makeModel()
        let rows = [
            KeybindingCatalog.jumpToWindow, KeybindingCatalog.jumpToLastApp,
            KeybindingCatalog.showLayoutPicker,
        ]
        #expect(
            model.markingOffSides(rows).allSatisfy { $0.unavailable == nil }
        )
        model.setKiwiHubSide(.windows, on: false)
        #expect(
            model.markingOffSides(rows).map(\.unavailable)
                == [.sideOff, .sideOff, nil]
        )
        #expect(ShortcutGap.caption(for: [.sideOff]) == nil)
        #expect(
            ShortcutGap.caption(for: [.sideOff, .noMoves])
                == ShortcutGap.noMoves.hint
        )
    }

    @Test("a gesture is marked by the action that opens an off side")
    func gestures() {
        let model = makeModel()
        let view = LuaAction(lua: KiwiHubSide.view.lua)
        let last = LuaAction(lua: KiwiHubSide.lastAppLua)
        let split = GestureAction.split(GestureSplit(arms: [.left: view]))
        func hints() -> [String?] {
            [
                model.sideOffHint(.run(view)), model.sideOffHint(.run(last)),
                model.sideOffHint(split, toward: .left),
                model.sideOffHint(split, toward: .right),
                model.sideOffHint(split), model.sideOffHint(nil),
            ]
        }
        #expect(hints().allSatisfy { $0 == nil })
        model.setKiwiHubSide(.view, on: false)
        let off = ShortcutGap.sideOff.hint
        #expect(hints() == [off, nil, off, nil, nil, nil])
        model.setKiwiHubSide(.windows, on: false)
        #expect(hints() == [off, off, off, nil, nil, nil])
    }

    @Test("a shortcut or gesture of an off side dims and links here")
    func otherPages() throws {
        let family = try squashed(
            "Components/Keybindings/KeybindingGroups.swift",
            "struct KeybindingFamilyRows: View"
        )
        #expect(family.contains("model.markingOffSides(expander."))
        let lua = try squashed(
            "Components/Lua/AdvancedLuaGroup+Row.swift",
            "func row("
        )
        #expect(lua.contains("line(binding,name:name,unavailable:offHint)"))
        #expect(
            lua.contains("ifoffHint!=nil{KiwiHubSideOffNote(model:model)}")
        )
        #expect(
            family.contains(
                "ifcommands.contains(where:{$0.unavailable==.sideOff}){"
                    + "KiwiHubSideOffNote(model:model)"
            )
        )
        for (path, view) in [
            ("GestureListRow.swift", "struct GestureListRow: View"),
            (
                "GestureDirectionRows.swift",
                "struct GestureDirectionRow: View"
            ),
        ] {
            let row = try squashed("Components/Gestures/" + path, view)
            #expect(
                row.contains(".keybindingRowStyle(unavailable:sideOffHint)"),
                Comment(rawValue: path)
            )
            #expect(
                row.contains(
                    "ifsideOffHint!=nil{KiwiHubSideOffNote(model:model)"
                ),
                Comment(rawValue: path)
            )
        }
    }

    /// The note's one link, whichever page draws it.
    @Test("the off note links to the page that turns the side on")
    func noteLinks() throws {
        let note = try squashed(
            "Components/KiwiHub/KiwiHubSidesCard.swift",
            "struct KiwiHubSideOffNote: View"
        )
        #expect(
            note.contains(
                "CrossReferenceRow(prose:KiwiHubSideWords.offLink,"
                    + "linkTitle:SettingsDestination.kiwiHub.title,"
                    + "destination:.kiwiHub,row:SettingsCatalog.kiwiHub.sides)"
            )
        )
    }
}
