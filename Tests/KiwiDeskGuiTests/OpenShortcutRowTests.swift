import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Personal's one open row (#4152): a sequence and a Lua binding
/// close each other, a Lua key's well belongs to its sequence, and
/// only the row or key that went closes with what took it.
@Suite("Open shortcut row (#4152)", .serialized)
@MainActor
struct OpenShortcutRowTests {
    @MainActor private struct Page {
        let model: SettingsModel
        let lua: UUID
        let sequence: UUID
        let key: UUID
        let other: UUID

        var stored: KeyBinding? { model.shortcutRow(key) }
    }

    private static func page() throws -> Page {
        let core = makeTestCore()
        core.onLog = { _ in }
        var key = KeyBinding(combo: "h", lua: "old()", kind: .custom)
        key.desc = "Tea"
        var branch = KeyBinding.sequence(combo: "w", label: "Windows")
        branch.steps = [key]
        var root = KeyBinding.sequence(combo: "ctrl+k", label: "Kitchen")
        root.steps = [branch]
        var other = KeyBinding.sequence(combo: "ctrl+j", label: "Other")
        other.steps = []
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(lua: "row()", kind: .custom), root, other,
                ]
            )
        ]
        try core.guiConfigStore.save(config)
        let model = makeTestModel(core: core)
        model.reload()
        model.pickRoot(.advanced)
        model.navigate(to: .shortcuts)
        let rows = try #require(model.config.layers.first?.bindings)
        let sequences = rows.filter(\.isSequence)
        return Page(
            model: model,
            lua: try #require(rows.first { !$0.isSequence }?.id),
            sequence: try #require(sequences.first?.id),
            key: try #require(sequences.first?.steps?.first?.steps?.first?.id),
            other: try #require(sequences.last?.id)
        )
    }

    @Test("one row is open: a sequence or a Lua binding")
    func oneRow() throws {
        let page = try Self.page()
        let model = page.model
        model.openLuaWell(page.lua)
        model.openSequence(page.sequence)
        #expect(model.nav.openRow == .sequence(page.sequence, key: nil))
        model.openLuaWell(page.key)
        #expect(model.nav.openRow?.id == page.sequence)
        #expect(model.nav.luaWell?.id == page.key)
        model.openSequence(page.other)
        #expect(model.nav.openRow == .sequence(page.other, key: nil))
        // A key's own editor opens the sequence it belongs to.
        model.openLuaWell(page.key)
        #expect(model.nav.openRow?.id == page.sequence)
        model.openLuaWell(page.lua)
        #expect(model.nav.openRow?.id == page.lua)
        // Only a sequence opens as one.
        model.openSequence(page.lua)
        #expect(model.nav.luaWell?.id == page.lua)
    }

    @Test("closing a key's Lua leaves its sequence open")
    func keyClosesAlone() throws {
        let page = try Self.page()
        let model = page.model
        for close in [SettingsModel.closeLuaWell, SettingsModel.cancelLuaWell]
        {
            model.openLuaWell(page.key)
            close(model)()
            #expect(model.nav.openRow == .sequence(page.sequence, key: nil))
        }
        model.openLuaWell(page.key)
        model.closeLuaBindingWell()
        #expect(model.nav.luaWell?.id == page.key)
        model.closeOpenRow()
        #expect(model.nav.openRow == nil)
        model.openLuaWell(page.lua)
        model.closeLuaBindingWell()
        #expect(model.nav.openRow == nil)
    }

    @Test("a key's Cancel puts back all its well holds, not its key")
    func keyCancel() throws {
        let page = try Self.page()
        let model = page.model
        model.openLuaWell(page.key)
        model.writeLuaWell(\.lua, "new()", of: page.key)
        model.writeLuaWell(\.desc, "Coffee", of: page.key)
        model.writeLuaWell(\.symbol, "cup.and.saucer", of: page.key)
        model.writeLuaWell(\.group, "Kitchen", of: page.key)
        #expect(page.stored?.lua == "new()")
        #expect(page.stored?.desc == "Coffee")
        model.editShortcutRow(page.key) { $0.combo = "j" }
        model.cancelLuaWell()
        #expect(page.stored?.lua == "old()")
        #expect(page.stored?.desc == "Tea")
        #expect(page.stored?.symbol == "")
        #expect(page.stored?.group == "")
        #expect(page.stored?.combo == "j")
    }

    /// "Lua…" opens the well over the key as it was, then empties it.
    @Test("Cancel after Lua… brings back the action the key had")
    func cancelKeepsAction() throws {
        let page = try Self.page()
        let model = page.model
        let action = KeyBinding(
            combo: "h",
            lua: "KiwiDesk.focus(\"left\")",
            kind: .navigation,
            label: "Focus left"
        )
        model.editShortcutRow(page.key) {
            var next = action
            next.id = $0.id
            $0 = next
        }
        model.openLuaWell(page.key)
        model.editShortcutRow(page.key) { $0 = SequenceTree.luaKey($0) }
        model.closeStaleRow()
        #expect(model.nav.luaWell?.id == page.key)
        #expect(page.stored?.lua == "")
        model.cancelLuaWell()
        #expect(page.stored == action)
        #expect(page.stored?.id == page.key)
    }

    @Test("folds last while their sequence is open")
    func folds() throws {
        let page = try Self.page()
        let model = page.model
        model.openSequence(page.sequence)
        model.nav.foldedBranches = [page.key]
        model.openLuaWell(page.key)
        model.closeLuaWell()
        #expect(model.nav.foldedBranches == [page.key])
        model.closeOpenRow()
        #expect(model.nav.foldedBranches.isEmpty)
        model.openSequence(page.sequence)
        model.nav.foldedBranches = [page.key]
        model.openSequence(page.other)
        #expect(model.nav.foldedBranches.isEmpty)
    }

    /// A load files known Lua under its action, which changes the row
    /// the draft holds.
    @Test("a Save that files a key's Lua keeps its sequence open")
    func filedKey() throws {
        let page = try Self.page()
        let model = page.model
        model.openLuaWell(page.key)
        let known = "KiwiDesk.focus(\"left\")"
        model.writeLuaWell(\.lua, known, of: page.key)
        try model.core.guiConfigStore.save(model.config)
        model.reload()
        #expect(page.stored?.kind == .navigation)
        #expect(page.stored?.lua == known)
        #expect(model.nav.openRow == .sequence(page.sequence, key: nil))
    }

    /// A binding's title is edited on its line, beside its open well.
    @Test("a binding's Cancel leaves its title alone")
    func bindingCancel() throws {
        let page = try Self.page()
        page.model.openLuaWell(page.lua)
        page.model.editShortcutRow(page.lua) { $0.desc = "Named" }
        page.model.cancelLuaWell()
        #expect(page.model.shortcutRow(page.lua)?.desc == "Named")
    }

    @Test("a revert closes the key it changed and keeps its sequence")
    func revert() throws {
        let page = try Self.page()
        let model = page.model
        model.openLuaWell(page.key)
        model.revertingUnderOpenRow {}
        #expect(model.nav.luaWell?.id == page.key)
        model.revertingUnderOpenRow {
            model.editShortcutRow(page.key) { $0.lua = "back()" }
        }
        #expect(model.nav.openRow == .sequence(page.sequence, key: nil))
        model.revertingUnderOpenRow {
            model.config.layers[0].bindings.removeAll {
                $0.id == page.sequence
            }
        }
        #expect(model.nav.openRow == nil)
    }

    /// The keys of a changed sequence come back as new ones, so a well
    /// over one shuts (#4312).
    @Test("a reload keeps a sequence open and shuts a changed key's well")
    func reload() throws {
        let page = try Self.page()
        let model = page.model
        model.openSequence(page.sequence)
        model.reload()
        #expect(model.nav.openRow == .sequence(page.sequence, key: nil))
        model.openLuaWell(page.key)
        model.writeLuaWell(\.lua, "typed()", of: page.key)
        model.nav.foldedBranches = [page.other]
        let held = model.heldGlobals
        model.reload()
        #expect(page.stored == nil)
        #expect(model.nav.openRow == .sequence(page.sequence, key: nil))
        model.nav.foldedBranches = []
        model.restoreGlobals(held)
        #expect(model.nav.foldedBranches == [page.other])
        #expect(model.nav.openRow?.id == page.sequence)
        #expect(model.nav.luaWell?.id == page.key)
        model.cancelLuaWell()
        #expect(page.stored?.lua == "old()")
    }

    @Test("a reload without the open sequence closes it")
    func reloadWithoutIt() throws {
        let page = try Self.page()
        let model = page.model
        model.openSequence(page.sequence)
        var stored = try #require(model.core.guiConfigStore.load())
        for at in stored.layers.indices {
            stored.layers[at].bindings.removeAll { $0.combo == "ctrl+k" }
        }
        try model.core.guiConfigStore.save(stored)
        model.reload()
        #expect(model.shortcutRow(page.sequence) == nil)
        #expect(model.nav.openRow == nil)
    }

    @Test("a row's button opens it, then closes it")
    func toggles() throws {
        let page = try Self.page()
        let model = page.model
        _ = model.toggleShortcutRow(page.sequence, true)
        #expect(model.nav.openRow == .sequence(page.sequence, key: nil))
        _ = model.toggleShortcutRow(page.key, true)
        #expect(model.nav.luaWell?.id == page.key)
        _ = model.toggleShortcutRow(page.key, true)
        #expect(model.nav.openRow == .sequence(page.sequence, key: nil))
        _ = model.toggleShortcutRow(page.sequence, true)
        #expect(model.nav.openRow == nil)
        _ = model.toggleShortcutRow(page.lua, true)
        #expect(model.nav.openRow?.id == page.lua)
        _ = model.toggleShortcutRow(page.lua, true)
        #expect(model.nav.openRow == nil)
    }

    /// A row swapped open asks for its line back; a closing one does
    /// not move the page.
    @Test("only an opening row asks the page to hold its line")
    func scrolls() throws {
        let page = try Self.page()
        let model = page.model
        let place = OpeningRowPlace(top: 40, height: 28, viewport: 900)
        model.shortcutsPage.rowPlaces[page.sequence] = place
        #expect(model.toggleShortcutRow(page.sequence, true) == nil)
        model.openLuaWell(page.lua)
        let scroll = model.toggleShortcutRow(page.sequence, true)
        #expect(scroll?.line == ShortcutRowLine.target(page.sequence))
        #expect(model.toggleShortcutRow(page.sequence, true) == nil)
    }

    @Test("an edit that takes the row or its Lua closes what stood there")
    func stale() throws {
        let page = try Self.page()
        let model = page.model
        model.openLuaWell(page.key)
        model.closeStaleRow()
        #expect(model.nav.luaWell?.id == page.key)
        model.editShortcutRow(page.key) {
            $0 = SequenceTree.shortcutKey($0, name: "Tea")
        }
        model.closeStaleRow()
        #expect(model.nav.openRow == .sequence(page.sequence, key: nil))
        model.config.layers[0].bindings.removeAll { $0.id == page.sequence }
        model.closeStaleRow()
        #expect(model.nav.openRow == nil)
    }

    @Test("folding a branch closes the Lua of a key inside it")
    func foldedWell() throws {
        let page = try Self.page()
        let model = page.model
        model.openLuaWell(page.key)
        model.closeFoldedWell(
            under: try #require(model.shortcutRow(page.other))
        )
        #expect(model.nav.luaWell?.id == page.key)
        let branch = try #require(
            model.shortcutRow(page.sequence)?.steps?.first
        )
        model.closeFoldedWell(under: branch)
        #expect(model.nav.openRow == .sequence(page.sequence, key: nil))
    }
}
