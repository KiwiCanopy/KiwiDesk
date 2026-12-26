import KiwiDeskCore
import SwiftUI

/// The section's reads of the draft.
extension ShortcutsSection {
    /// The Lua bindings section's shut line: the selected layer's
    /// bindings by name once one exists, or what one is.
    var luaSummary: String {
        let names = bindingsBinding.wrappedValue
            .filter(ShortcutsGates.isLuaBinding)
            .map(AdvancedLuaGroup.rowName)
        guard !names.isEmpty else {
            return L("shortcuts.lua.summary", "Bind any Lua to a key")
        }
        return LocalizedList.join(names)
    }

    /// Holds an opening row's line in place (`OpeningRowScroll`).
    func hold(_ scroll: OpeningRowScroll?, _ proxy: ScrollViewProxy) {
        guard let scroll else { return }
        let row = model.nav.openRow?.id
        targetScroll?.cancel()
        targetScroll = scroll.hold(proxy, reduceMotion: reduceMotion) {
            row != nil && model.nav.openRow?.id == row
        }
    }

    /// Family-to-rows expansion for the selected layer.
    var expander: ShortcutsFamilyRows {
        ShortcutsFamilyRows.ofDraft(model, layer: selected)
    }
}
