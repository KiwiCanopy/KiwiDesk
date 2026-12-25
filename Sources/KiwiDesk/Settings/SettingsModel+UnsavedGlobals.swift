import Foundation
import KiwiDeskCore

/// The global edits a Save did not write, put back over the page it
/// reloads (#4071, #4077).
extension SettingsModel {
    struct UnsavedGlobals {
        let config: GuiConfig
        let desktops: BindingEdits
        /// `reachPage` at the Save.
        let page: String?
        let openRow: OpenShortcutRow?
        let foldedBranches: Set<UUID>
    }

    var heldGlobals: UnsavedGlobals {
        UnsavedGlobals(
            config: config,
            desktops: bindingEdits,
            page: reachPage,
            openRow: nav.openRow,
            foldedBranches: nav.foldedBranches
        )
    }

    /// Lays `held` over the reloaded page as unsaved edits. A page
    /// that moved, or gained its checklist in this Save, keeps its own
    /// rules: the held ones were resolved for another. The Space list
    /// is Core's to store (`syncGuiSpacesToLive`), and a binding goes
    /// back per edit, since Core writes rows of that map too (#2324).
    func restoreGlobals(_ held: UnsavedGlobals) {
        var page = config
        Self.copyGlobals(from: held.config, into: &page)
        page.format = config.format
        page.spaces = config.spaces
        page.profileBindings = config.profileBindings
        if reachPage != held.page {
            Self.copyRuleHalf(from: config, into: &page)
        }
        config = page
        restoreBindings(held.desktops)
        reopenRow(held.openRow, folded: held.foldedBranches)
    }
}
