import Foundation
import Testing

/// Who calls the open row's doors (#4152): a view that took the row,
/// its Lua or its branch away without them would leave a well open
/// over nothing, and Escape dead.
@Suite("Open shortcut row wiring (#4152)")
struct OpenShortcutRowWiringTests {
    private static let node = "Keybindings/Sequences/SequenceNodeRow"

    private static func body(
        _ declaration: String,
        in file: String
    ) throws -> String {
        let raw = try source(file)
        return try #require(
            SourceScan.declarationBody(after: declaration, in: raw)
        ).filter { !$0.isWhitespace }
    }

    private static func source(_ file: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/\(file).swift"
                )
        )
    }

    @Test("an edit that takes a row or its Lua closes what stood there")
    func staleDoors() throws {
        let node = "Components/" + Self.node
        let rewrite = try Self.body("func rewrite(", in: node)
        #expect(rewrite.hasSuffix("model.closeStaleRow()"))
        let remove = try Self.body("private func remove()", in: node)
        #expect(
            remove.contains("editing.remove(node.id)model.closeStaleRow()")
        )
        let binding = try Self.body(
            "func remove(_ id: UUID)",
            in: "Components/Lua/AdvancedLuaGroup"
        )
        #expect(binding.hasSuffix("model.closeStaleRow()"))
        // Every new action goes through `rewrite`, but the change to
        // Lua, which its open well needs.
        let action = try Self.source(node + "+Action")
            .filter { !$0.isWhitespace }
        #expect(
            action.components(separatedBy: "editing.update(").count == 2
        )
        #expect(
            action.contains(
                "{toggleLua()}editing.update(node.id){"
                    + "$0=SequenceTree.luaKey($0)}"
            )
        )
        #expect(action.components(separatedBy: "rewrite{").count == 5)
    }

    @Test("a closed well hands focus to a control its line still has")
    func focusBack() throws {
        let action = try Self.source("Components/" + Self.node + "+Action")
            .filter { !$0.isWhitespace }
        #expect(
            action.contains(
                "actionMenu.focused(tree.focus,equals:.action(node.id))"
            )
        )
        #expect(
            action.contains(
                "kind==.customtree.focus.wrappedValue="
                    + "isLua?.lua(node.id):.action(node.id)"
            )
        )
    }

    @Test("a fold closes the Lua of a key it hides")
    func foldDoor() throws {
        let fold = try Self.body(
            "var fold:",
            in: "Components/" + Self.node + "+Keys"
        )
        #expect(
            fold.contains(
                "foldedBranches.insert(node.id)"
                    + "model.closeFoldedWell(under:node)"
            )
        )
    }

    @Test("Escape closes the tree while no key's Lua is open")
    func escapeDoor() throws {
        let file = "Components/" + Self.node + "+Keys"
        let keys = try Self.body("var keys:", in: file)
        #expect(keys.contains(".background{ifisLeader{escapeRoute}}"))
        let route = try Self.body("var escapeRoute:", in: file)
        #expect(route.hasPrefix("ifmodel.nav.luaWell==nil{Button("))
        #expect(
            route.contains("model.toggleShortcutRow(node.id,reduceMotion)")
        )
        #expect(route.contains("focus.wrappedValue=.toggle(node.id)"))
        #expect(route.contains(".keyboardShortcut(.cancelAction)"))
    }

    @Test("Add Sequence brings the new row into view when one closes")
    func addDoor() throws {
        let add = try Self.body(
            "private func add()",
            in: "Sections/KeySequencesCard"
        )
        #expect(
            add.contains(
                "letcloses=model.nav.openRow!=nil"
                    + "model.openSequence(leader.id)ifcloses{onScroll("
                    + "ShortcutRowScroll(line:ShortcutRowLine"
                    + ".target(leader.id),anchor:.center))}"
            )
        )
    }
}
