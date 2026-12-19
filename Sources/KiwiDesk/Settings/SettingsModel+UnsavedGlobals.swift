import KiwiDeskCore

/// The global edits a Save did not write, put back over the page it
/// reloads (#4071).
extension SettingsModel {
    struct UnsavedGlobals {
        let config: GuiConfig
        let bindings: BindingEdits
        /// `reachPage` at the Save.
        let page: String?
    }

    var heldGlobals: UnsavedGlobals {
        UnsavedGlobals(
            config: config,
            bindings: bindingEdits,
            page: reachPage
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
        held.bindings.apply(to: &page.profileBindings)
        if reachPage != held.page {
            Self.copyRuleHalf(from: config, into: &page)
        }
        config = page
    }
}
