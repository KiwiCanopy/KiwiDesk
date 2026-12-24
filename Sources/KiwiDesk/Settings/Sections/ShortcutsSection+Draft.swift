import KiwiDeskCore
import SwiftUI

/// The section's reads of the draft.
extension ShortcutsSection {
    var advancedDrawerCaption: String {
        L(
            "shortcuts.advanced.caption",
            "This is the "
                + "power-user escape hatch — the "
                + "groups above cover the built-in "
                + "actions."
        )
    }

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

    /// Family-to-rows expansion for the selected layer.
    var expander: ShortcutsFamilyRows {
        ShortcutsFamilyRows.ofDraft(model, layer: selected)
    }
}
