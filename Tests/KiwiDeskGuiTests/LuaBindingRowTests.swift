import Foundation
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// A Lua binding's Settings row (#2544 ▸ Ruling): its Description,
/// symbol and shortcut group write the binding, its Lua reads as one
/// line, the popover editor writes the draft as it is typed, and the
/// symbol picker offers symbols alone. Source scans, off the main actor.
@Suite("Lua binding row")
struct LuaBindingRowTests {
    private static func source(_ path: String) throws -> String {
        SourceScan.stripComments(
            try String(
                contentsOf: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Settings/Components/\(path)"
                    ),
                encoding: .utf8
            )
        )
        .split(whereSeparator: \.isWhitespace)
        .joined()
    }

    @Test("a body reads as its first line")
    func bodyShape() {
        #expect(LuaBodyShape.firstLine("\nfirst()\nsecond()\n") == "first()")
        #expect(LuaBodyShape.firstLine("").isEmpty)
    }

    /// One line, led by the symbol; the Lua is grey text beside the
    /// title, dropped where the card is narrow (#4152).
    @Test("symbol, title, code button, Lua, reach, keys, remove")
    func lineOrder() throws {
        let row = try Self.source("Lua/AdvancedLuaGroup+Row.swift")
        let start = try #require(
            row.range(
                of: "ShortcutKeyRow(textIndent:"
                    + "SettingsMetrics.iconButtonTextIndent,"
                    + "unavailable:unavailable){"
            )
        )
        var rest = row[start.upperBound...]
        for part in [
            "ShortcutSymbolPicker.lua(binding.symbol,name:name)",
            "TextField(", "LuaEditButton(", "ifshowsLuaLine{luaLine(",
            "KeyReachColumn(", "recorder(binding,name:name)",
            "KeyReachTrash(",
        ] {
            let found = try #require(rest.range(of: part), "\(part)")
            rest = rest[found.upperBound...]
        }
    }

    @Test("the fields write the binding's own description, symbol, group")
    func fieldsWriteTheBinding() throws {
        let row = try Self.source("Lua/AdvancedLuaGroup+Row.swift")
        #expect(row.contains("text:binding.desc)"))
        #expect(
            row.contains("ShortcutSymbolPicker.lua(binding.symbol,name:name)")
        )
        // One picker for every symbol field (#3162): `</>` for none,
        // and it speaks the symbol it shows (gui-layout.md, #812).
        let picker = try Self.source("Lua/ShortcutSymbolPicker.swift")
        #expect(
            picker.contains(
                "IconPicker(icon:$symbol,preview:.chip,"
                    + "symbolsOnly:true,placeholder:placeholder,compact:true)"
            )
        )
        #expect(
            picker.contains(
                ".accessibilityValue(symbol.isEmpty?spokenDefault:symbol)"
            )
        )
        #expect(
            picker.contains(
                "placeholder:LuaMark.symbol,spokenDefault:"
                    + "L(\"shortcuts.lua.default_symbol\",\"</>\")"
            )
        )
        let group = try Self.source("Lua/AdvancedLuaGroup.swift")
        #expect(group.contains("row($binding)"))
    }

    /// One binding to VoiceOver, named as KiwiHub names it.
    @Test("the row speaks as one binding, by its name")
    func rowSpeaksByName() throws {
        let row = try Self.source("Lua/AdvancedLuaGroup+Row.swift")
        #expect(
            row.contains(
                ".accessibilityElement(children:.contain)"
                    + ".accessibilityLabel(name)"
            )
        )
        #expect(row.contains("KeyRecorderField(name:name,"))
        #expect(
            try Self.source("Lua/LuaWell.swift").contains("rowName:name,")
        )
    }

    /// `</>` is the icon of a row that has none, so the button beside
    /// it draws something else (#4152).
    @Test("the Lua button is not the row's default icon")
    func luaButtonIsAWord() throws {
        let button = try Self.source("Lua/LuaEditButton.swift")
        #expect(
            button.contains(
                "Button(action:action){"
                    + "Text(L(\"shortcuts.lua.edit_button\",\"Lua\"))"
            )
        )
        #expect(!button.contains("LuaMark"))
        let picker = try Self.source("Lua/ShortcutSymbolPicker.swift")
        #expect(picker.contains("placeholder:LuaMark.symbol,"))
    }

    /// The body is the draft's from the first keystroke, so a click
    /// away keeps it and no write can land after a Save or a Revert;
    /// only Cancel puts the opening body back.
    @Test("the editor writes as typed, Cancel restores")
    func editorWritesLive() throws {
        let editor = try Self.source("Lua/LuaBindingEditor.swift")
        #expect(editor.contains("LuaBodyBox(text:typed,"))
        #expect(editor.contains("set:{written=$0text=$0}"))
        #expect(!editor.contains("onDisappear"))
        #expect(
            editor.contains(
                "privatefunccancel(){iftext==written{text=seed}dismiss()}"
            )
        )
    }

    /// A shortcut's symbol is an SF Symbol name, so nothing else is
    /// offered (`docs/design-decisions.md` ▸ the icon picker).
    @Test("the symbol picker offers symbols alone")
    func symbolsOnly() throws {
        let picker = try Self.source("Icons/IconPicker.swift")
        #expect(picker.contains("ifsearch.trimmed.isEmpty,!symbolsOnly{"))
        #expect(picker.contains("if!symbolsOnly{gridSection("))
        #expect(
            picker.contains("ifSelf.takesText(query,symbolsOnly:symbolsOnly){")
        )
        #expect(!IconPicker.takesText("A", symbolsOnly: true))
        #expect(IconPicker.takesText("A", symbolsOnly: false))
        #expect(
            picker.contains(".filter{!symbolsOnly||isSymbolName($0)}")
        )
        #expect(
            picker.contains(
                "choices:symbolsOnly?IconCatalog.symbols:tab.choices"
            )
        )
    }
}
