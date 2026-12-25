import AppKit
import KiwiDeskCore

/// Every door to the open Lua well (#4152). Typing goes to the draft
/// as it is made; only `cancelLuaWell` takes it back.
extension SettingsModel {
    func openLuaWell(_ id: UUID, isNew: Bool = false) {
        commitFocusedField()
        guard let root = shortcutRoot(of: id), var well = well(over: id)
        else { return }
        well.isNew = isNew
        shortcutsPage.wellFocus = id
        if root.id == id {
            shortcutsPage.drawers.keepOpen(
                SettingsCatalog.shortcuts.luaBindings.control.id
            )
            nav.openRow = .lua(well)
        } else {
            nav.openRow = .sequence(root.id, key: well)
        }
    }

    func closeLuaWell() {
        guard nav.luaWell != nil else { return }
        commitFocusedField()
        nav.closeWell()
        dropClickedFocus()
    }

    /// The Lua bindings section folded: a sequence stays as it is.
    func closeLuaBindingWell() {
        if case .lua = nav.openRow { closeLuaWell() }
    }

    /// Closes first: the group field commits as it leaves, which
    /// `writeLuaWell` then refuses.
    func cancelLuaWell() {
        guard let well = nav.luaWell else { return }
        nav.closeWell()
        editShortcutRow(well.id) { row in
            if var key = well.key {
                // Its recorder stands on the line, outside the well.
                key.combo = row.combo
                row = key
            } else {
                row.lua = well.lua
                row.group = well.group
            }
        }
        if well.isNew, shortcutRow(well.id) == KeyBinding(kind: .custom) {
            for layer in config.layers.indices {
                config.layers[layer].bindings.removeAll { $0.id == well.id }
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

    /// Writes one of the row's fields while its well is open.
    func writeLuaWell(
        _ field: WritableKeyPath<KeyBinding, String>,
        _ value: String,
        of id: UUID
    ) {
        guard nav.luaWell?.id == id else { return }
        editShortcutRow(id) { $0[keyPath: field] = value }
    }

    /// A well over what the row `id` names holds now.
    func well(over id: UUID) -> OpenLuaWell? {
        shortcutRow(id).map {
            OpenLuaWell(
                id: id,
                lua: $0.lua,
                group: $0.group,
                key: shortcutRoot(of: id)?.id == id ? nil : $0
            )
        }
    }
}
