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

    /// Holds an opening well's line in place, or brings the well into
    /// view, at the well's own pace. Asked again once the well stands:
    /// a page shorter than the window has nowhere to scroll until then.
    func hold(_ scroll: ShortcutRowScroll?, _ proxy: ScrollViewProxy) {
        guard let scroll else { return }
        let go = {
            withAnimation(SettingsDisclosureMotion.open(reduceMotion)) {
                proxy.scrollTo(scroll.line, anchor: scroll.anchor)
            }
        }
        go()
        let row = model.nav.openRow?.id
        targetScroll?.cancel()
        targetScroll = Task { @MainActor in
            try? await Task.sleep(
                nanoseconds: SettingsReveal.nanoseconds(
                    SettingsDisclosureMotion.duration + SettingsReveal.settle
                )
            )
            guard !Task.isCancelled, let row,
                model.nav.openRow?.id == row
            else { return }
            go()
        }
    }

    /// Family-to-rows expansion for the selected layer.
    var expander: ShortcutsFamilyRows {
        ShortcutsFamilyRows.ofDraft(model, layer: selected)
    }
}
