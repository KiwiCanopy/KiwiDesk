import AppKit
import KiwiDeskCore

/// The Lua binding open in its row's well (#4152): one on the page,
/// kept on `nav` since the lazy page drops the row's own state as it
/// scrolls away.
struct OpenLuaWell: Equatable {
    let id: UUID
    /// What Cancel puts back: the row's as the well opened, or as the
    /// last Save left it.
    let lua: String
    let group: String
    /// Made by Add binding and never saved, so Cancel may take it.
    var isNew = false
}

/// Every door to the well. Typing goes to the draft as it is made;
/// only `cancelLuaWell` takes it back.
extension SettingsModel {
    func openLuaWell(_ id: UUID, isNew: Bool = false) {
        commitFocusedField()
        guard let row = luaRow(id) else { return }
        shortcutsPage.wellFocus = id
        shortcutsPage.drawers.keepOpen(
            SettingsCatalog.shortcuts.luaBindings.control.id
        )
        nav.luaWell = OpenLuaWell(
            id: id,
            lua: row.lua,
            group: row.group,
            isNew: isNew
        )
    }

    func closeLuaWell() {
        guard nav.luaWell != nil else { return }
        commitFocusedField()
        nav.luaWell = nil
        dropClickedFocus()
    }

    /// Closes first: the group field commits as it leaves, which
    /// `writeLuaWell` then refuses.
    func cancelLuaWell() {
        guard let well = nav.luaWell else { return }
        nav.luaWell = nil
        editLuaRow(well.id) { rows, index in
            rows[index].lua = well.lua
            rows[index].group = well.group
            if well.isNew, rows[index] == KeyBinding(kind: .custom) {
                rows.remove(at: index)
            }
        }
        dropClickedFocus()
    }

    /// After a click that closed the well nothing keeps focus: the
    /// field with the caret goes, and the page would take its focus
    /// and ring itself, whose own refusal sees no change
    /// (`ClickBornFocus`). The Settings window itself: a ↺ is clicked
    /// in a popover, which is key then.
    func dropClickedFocus() {
        guard !SettingsInputSource.movesFocus else { return }
        NSApp?.windows.first { $0.delegate is SettingsWindowController }?
            .makeFirstResponder(nil)
    }

    /// After a reload: a row still here holds what is stored now, so
    /// Cancel goes back to that; one the reload changed is gone.
    func settleLuaWell() {
        guard let well = nav.luaWell else { return }
        nav.luaWell = luaRow(well.id).map {
            OpenLuaWell(id: well.id, lua: $0.lua, group: $0.group)
        }
    }

    /// Runs a row's ↺, which closes the well over a row it changed:
    /// its Cancel would bring back what ↺ took.
    func revertingUnderLuaWell(_ revert: () -> Void) {
        let before = nav.luaWell.flatMap { luaRow($0.id) }
        revert()
        guard let well = nav.luaWell, luaRow(well.id) != before else { return }
        nav.luaWell = nil
        dropClickedFocus()
    }

    /// Puts back the well a refused Save's reload closed.
    func reopenLuaWell(_ held: OpenLuaWell?) {
        guard let held, luaRow(held.id) != nil else { return }
        nav.luaWell = held
    }

    /// The page's layer and part move through these two, so a value
    /// still being typed lands before the well goes: the fields refuse
    /// a write once it has.
    func pickShortcutsLayer(_ name: String) {
        if name != nav.shortcutsLayerSelection { closeLuaWell() }
        nav.shortcutsLayer = name
    }

    func pickShortcutsPart(_ part: ShortcutsSegment) {
        if part != nav.shortcutsSegmentSelection { closeLuaWell() }
        nav.shortcutsSegment = part
    }

    /// Writes one of the row's fields while its well is open.
    func writeLuaWell(
        _ field: WritableKeyPath<KeyBinding, String>,
        _ value: String,
        of id: UUID
    ) {
        guard nav.luaWell?.id == id else { return }
        editLuaRow(id) { rows, index in rows[index][keyPath: field] = value }
    }

    private func luaRow(_ id: UUID) -> KeyBinding? {
        config.layers.lazy.flatMap(\.bindings).first { $0.id == id }
    }

    private func editLuaRow(
        _ id: UUID,
        _ edit: (inout [KeyBinding], Int) -> Void
    ) {
        for layer in config.layers.indices {
            guard
                let index = config.layers[layer].bindings.firstIndex(
                    where: { $0.id == id }
                )
            else { continue }
            edit(&config.layers[layer].bindings, index)
            return
        }
    }
}
