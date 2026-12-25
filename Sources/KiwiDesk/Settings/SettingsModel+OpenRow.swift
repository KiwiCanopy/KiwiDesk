import KiwiDeskCore
import SwiftUI

/// Every door to Personal's one open row as a whole; its well's own
/// are in `SettingsModel+LuaWell`.
extension SettingsModel {
    /// Opens a sequence's keys under it, closing any other row.
    func openSequence(_ id: UUID) {
        commitFocusedField()
        guard shortcutRow(id)?.isSequence == true else { return }
        nav.openRow = .sequence(id, key: nil)
    }

    /// Opens or closes what stands under a row, or a sequence key's
    /// Lua, from the button on its line. Answers the scroll that keeps
    /// that line where it was clicked.
    func toggleShortcutRow(
        _ id: UUID,
        _ reduceMotion: Bool
    ) -> LuaWellScroll? {
        let isKey = shortcutRoot(of: id)?.id != id
        let open = isKey ? nav.luaWell?.id : nav.openRow?.id
        let anchor = shortcutsPage.luaPlaces[id]?.anchor(
            swapping: open != nil,
            room: LuaWell.room + (isKey ? LuaWell.faceRoom : 0)
                + SettingsMetrics.savePillClearance
        )
        withAnimation(SettingsDisclosureMotion.open(reduceMotion)) {
            if open == id {
                isKey ? closeLuaWell() : closeOpenRow()
            } else if shortcutRow(id)?.isSequence == true {
                openSequence(id)
            } else {
                openLuaWell(id)
            }
        }
        guard open != id, let anchor else { return nil }
        return LuaWellScroll(line: ShortcutRowLine.target(id), anchor: anchor)
    }

    /// Closes the row and any well inside it.
    func closeOpenRow() {
        guard nav.openRow != nil else { return }
        commitFocusedField()
        nav.openRow = nil
        dropClickedFocus()
    }

    /// After an edit that may have taken the open row away, or the
    /// Lua its well stood over.
    func closeStaleRow() {
        guard let open = nav.openRow else { return }
        if shortcutRow(open.id) == nil {
            nav.openRow = nil
        } else if let well = open.well,
            shortcutRow(well.id)?.kind != .custom
        {
            nav.luaWell = nil
        } else {
            return
        }
        dropClickedFocus()
    }

    /// Closes the well of a key a folding branch takes out of sight.
    func closeFoldedWell(under branch: KeyBinding) {
        guard let well = nav.luaWell,
            SequenceTree.node(well.id, in: branch) != nil
        else { return }
        closeLuaWell()
    }

    /// After a reload: a well still here holds what is stored now, so
    /// Cancel goes back to that; a row the reload changed is gone.
    func settleOpenRow() {
        guard let open = nav.openRow else { return }
        guard shortcutRow(open.id) != nil else {
            nav.openRow = nil
            return
        }
        nav.luaWell = open.well.flatMap { well(over: $0.id) }
    }

    /// Runs a row's ↺, which closes a well over the row it changed:
    /// its Cancel would bring back what ↺ took.
    func revertingUnderOpenRow(_ revert: () -> Void) {
        let before = nav.luaWell.flatMap { shortcutRow($0.id) }
        revert()
        guard let open = nav.openRow else { return }
        if shortcutRow(open.id) == nil {
            nav.openRow = nil
        } else if let well = open.well, shortcutRow(well.id) != before {
            nav.luaWell = nil
        } else {
            return
        }
        dropClickedFocus()
    }

    /// Puts back the row a refused Save's reload closed.
    func reopenRow(_ held: OpenShortcutRow?) {
        guard let held, shortcutRow(held.id) != nil else { return }
        nav.openRow = held
        if let well = held.well, shortcutRow(well.id) == nil {
            nav.luaWell = nil
        }
    }

    /// The page's layer and part move through these two, so a value
    /// still being typed lands before the row closes: the fields
    /// refuse a write once it has.
    func pickShortcutsLayer(_ name: String) {
        if name != nav.shortcutsLayerSelection { closeOpenRow() }
        nav.shortcutsLayer = name
    }

    func pickShortcutsPart(_ part: ShortcutsSegment) {
        if part != nav.shortcutsSegmentSelection { closeOpenRow() }
        nav.shortcutsSegment = part
    }

    /// A row of any layer, or a key inside a sequence.
    func shortcutRow(_ id: UUID) -> KeyBinding? {
        shortcutRoot(of: id).flatMap { SequenceTree.node(id, in: $0) }
    }

    /// The row holding `id`: the row itself, or its sequence.
    func shortcutRoot(of id: UUID) -> KeyBinding? {
        config.layers.lazy.flatMap(\.bindings).first {
            SequenceTree.node(id, in: $0) != nil
        }
    }

    /// Rewrites the row or key `id` names, in whichever layer.
    func editShortcutRow(
        _ id: UUID,
        _ change: (inout KeyBinding) -> Void
    ) {
        for layer in config.layers.indices {
            let rows = config.layers[layer].bindings
            guard
                let index = rows.firstIndex(where: {
                    SequenceTree.node(id, in: $0) != nil
                })
            else { continue }
            config.layers[layer].bindings[index] =
                SequenceTree.updating(id, in: rows[index], change)
            return
        }
    }
}
