import KiwiDeskCore

/// The Simple / Advanced roots (#2737) and the facts Simple's
/// header draws.
extension SettingsModel {
    /// Whether the window draws Simple's page: its root, outside
    /// the Lua editor. A navigation flips the root to Advanced, and
    /// Simple keeps the page Advanced shows next (#4152).
    var showsSimple: Bool {
        settingsRoot == .simple && !editingLua
    }

    /// Whether Simple draws the Screen menu: on two or more screens
    /// only, hidden rather than greyed on one (#2737 ruling 17).
    var offersScreenMenu: Bool { displays.count >= 2 }

    /// The switch's pick, the one write of the stored root. Simple
    /// edits the loaded profile only, so leaving a stored target
    /// for it goes through the profile switch's discard question.
    /// Picking the root already on screen still stores it: after a
    /// landing the screen shows Advanced while Simple is stored.
    func pickRoot(_ root: SettingsRoot) {
        let apply = { [self] in
            if root != settingsRoot { closeLuaWell() }
            show(root, arrival: .drops)
            SettingsRootPreference.write(root, to: preferences)
        }
        guard root == .simple, settingsRoot != .simple,
            editingStoredProfile
        else { return apply() }
        discardingEdits(
            message: L(
                "discard.switch_profile.message",
                "Switching profiles drops the edits you "
                    + "haven't saved."
            ),
            confirmLabel: L(
                "discard.switch_profile.confirm",
                "Discard & switch"
            )
        ) { [self] in
            selectEditTarget(nil)
            apply()
        }
    }

    /// A fresh open on Simple edits the loaded profile: a stored
    /// target an Advanced page picked does not outlive the close,
    /// which already reverted its draft.
    func settleSimpleTarget() {
        if settingsRoot == .simple, editingStoredProfile {
            selectEditTarget(nil)
        }
    }

    /// Leaves Simple through a named door — a "… in Advanced ›"
    /// link — for this window only; the stored choice stays the
    /// user's pick. With an anchor the landing's own navigation
    /// flips the root; without one Advanced shows its last page.
    func openAdvanced(_ anchor: SettingsAnchor? = nil) {
        guard let anchor else { return show(.advanced, arrival: .drops) }
        land(on: anchor)
    }

    /// A save pill row's jump (#2737 ruling 12): on Simple, a row
    /// whose control Simple draws stays there; any other row lands
    /// on its Advanced page.
    func jump(to row: SettingsDiffRow) {
        if showsSimple, SimpleCoverage.draws(row, in: self) { return }
        guard let anchor = SettingsDiffJump.anchor(for: row) else {
            return
        }
        land(on: anchor)
    }

    /// The tour's landing, by the root this window shows (#2737
    /// ruling 15, amended 2026-11-13): on Simple, its Mac
    /// Checklist block (#3290); on Advanced — stored, or this
    /// window only — its page. Called once the open has settled
    /// the root (`SettingsWindowController.show(landingFromTour:)`).
    func landFromTour(_ destination: SettingsDestination) {
        guard !showsSimple else {
            if destination == .macChecklist {
                nav.simpleChecklistLanding = true
            }
            return
        }
        land(on: SettingsAnchor(destination: destination))
    }

    /// What Simple hides that the draft holds: App Rules, every
    /// layer but the default, and Lua bindings and Apple Shortcut
    /// keys across all layers.
    var simpleHiddenCounts: SimpleHiddenCounts {
        SimpleHiddenCounts(
            appRules: appRuleCount,
            layers: config.layers.filter { !$0.isDefault }.count,
            luaBindings: config.layers.flatMap(\.bindings)
                .filter(ShortcutsGates.isLuaBinding).count,
            appleShortcuts: config.layers.flatMap(\.bindings)
                .filter(AppleShortcutAction.isRow).count
        )
    }

    /// What is running: the loaded profile, else the layout that
    /// stands in for one.
    var liveTargetTitle: String {
        if let profile = activeProfile { return profile }
        if let standard = activeStandard {
            return L(
                "profile_header.title.standard",
                "Standard: %1$@",
                standardDisplayName(
                    standard,
                    title: activeStandardTitle
                )
            )
        }
        return L(
            "profile_header.title.transient",
            "Transient layout"
        )
    }

    /// The profile this window edits — Simple's title and the
    /// profile chip's face.
    var editTargetTitle: String { editingProfile ?? liveTargetTitle }
}
