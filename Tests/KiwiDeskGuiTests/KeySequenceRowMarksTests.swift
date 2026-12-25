import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What a key sequence's lines draw (#3241, #4152 ▸ lane 5c): a
/// branch's fold in the gutter and its icon and name in place, a Lua
/// key's pop-up with its Lua button beside it, and the count on the
/// sequence's own row.
@Suite("Key sequence row marks (#3241)")
@MainActor
struct KeySequenceRowMarksTests {
    private static func body(
        _ declaration: String,
        in name: String
    ) throws -> String {
        let raw = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/"
                        + "Keybindings/Sequences/" + name
                )
        )
        let body = try #require(
            SourceScan.declarationBody(after: declaration, in: raw)
        )
        return body.filter { !$0.isWhitespace }
    }

    @Test("a branch's fold hangs in the gutter, before its recorder")
    func foldInGutter() throws {
        let line = try Self.body("var keyLine:", in: "SequenceNodeRow.swift")
        #expect(line.hasPrefix("recorder.fixedSize().layoutPriority(1)"))
        #expect(
            line.contains(
                "horizontal:.leading,vertical:.shortcutLine)){"
                    + "ifnode.isSequence{fold.offset(x:-Self.step)}}"
            )
        )
        let fold = try Self.body("var fold:", in: "SequenceNodeRow+Keys.swift")
        // The line stops at the chevron instead of crossing it.
        #expect(
            fold.contains(
                ".background(SettingsTheme.card.frame(width:14,height:30))"
            )
        )
    }

    @Test("a branch is named in place, a Lua key edits from its line")
    func lineParts() throws {
        let line = try Self.body("var keyLine:", in: "SequenceNodeRow.swift")
        #expect(
            line.contains(
                "ifnode.isSequence{branchFace}else{action"
                    + "ifnode.kind==.custom{luaButton}"
            )
        )
        let menu = try Self.body(
            "var actionMenu:",
            in: "SequenceNodeRow+Action.swift"
        )
        #expect(!menu.contains("onEditLua"))
        #expect(menu.contains("marksKind:true,"))
        let glyph = try Self.body(
            "@ViewBuilder var commandGlyph:",
            in: "SequenceActionMenu+Trigger.swift"
        )
        #expect(
            glyph.hasPrefix(
                "ifmarksKind,face.kind==.custom{"
                    + "ifletsymbol=face.symbol{"
                    + "ShortcutGlyphView(glyph:.symbol(symbol))}"
                    + "else{Image(systemName:Self.luaSymbol)"
            )
        )
        #expect(
            glyph.contains("ShortcutsReferenceBuilder.icon(for:command)")
        )
    }

    @Test("a Lua key's own icon leads its pop-up")
    func ownIcon() {
        var key = KeyBinding(combo: "h", lua: "x()", kind: .custom)
        #expect(SequencePickFace(key).symbol == nil)
        key.symbol = "flame"
        #expect(SequencePickFace(key).symbol == "flame")
    }

    @Test("the count is every key of the tree, branches included")
    func count() {
        let end = KeyBinding(combo: "h", lua: "KiwiDesk.x()")
        let branch = KeyBinding.sequence(combo: "w", steps: [end, end])
        let root = KeyBinding.sequence(combo: "ctrl+k", steps: [branch, end])
        #expect(SequenceTree.keyCount(root) == 4)
        #expect(SequenceTree.keyCount(.sequence(combo: "ctrl+k")) == 0)
        #expect(SequenceTree.keyCount(end) == 0)
    }
}
