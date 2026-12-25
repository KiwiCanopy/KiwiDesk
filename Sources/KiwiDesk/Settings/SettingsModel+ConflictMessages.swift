import Foundation
import KiwiDeskCore

/// Keybinding conflict warning banner formatting for SettingsModel.
extension SettingsModel {
    /// The ONE aggregate conflict read (#1094/#1105). An
    /// aggregate surface takes this — never a `KeybindingConflicts`
    /// aggregate directly, which cannot know the live enabled
    /// state; `ConflictAccessorRoutingTests` holds the family to
    /// its allow-list.
    func actionableConflicts() -> [Conflict] {
        KeybindingConflicts.actionable(
            in: config.layers,
            disabledSystemShortcuts: disabledSystemShortcuts(),
            distinguishingSides: appWide.modifierSides
        )
        .filter { !standsDown($0) }
    }

    /// The per-shortcut half of the verdict (#1105): which
    /// register chords macOS has switched OFF right now. A row
    /// surface narrating dormancy (#1126) is handed this —
    /// never the reader or `SystemShortcutEnablement` itself.
    func disabledSystemShortcuts() -> Set<SystemShortcut> {
        systemShortcutState().disabled
    }

    /// The whole live reading a row surface narrates from (#3319):
    /// the switched-off set and the other input-source chord. A
    /// section wires it once into `\.systemShortcutState`.
    func systemShortcutState() -> SystemShortcutState {
        var state = SystemShortcutState.live(reading: readSymbolicHotkey)
        state.sides = appWide.modifierSides
        state.tapRefused =
            coreHold != .running || core.keys.tapIsRefused
        return state
    }

    /// Live derived banner text reflecting active conflicts
    /// (`KeybindingConflicts`).
    var liveKeybindingBanner: String? {
        guard keybindingWarning != nil else { return nil }
        return formatConflicts(actionableConflicts())
    }

    /// Evaluates conflict state after recording a combo. An edit
    /// leaving some OTHER row conflicting only refreshes the
    /// banner if already shown — an unrelated valid edit must not
    /// newly pop it open.
    func noteRecordedCombo(
        _ binding: KeyBinding,
        in bindings: [KeyBinding]
    ) {
        let list = actionableConflicts()
        if let conflict = KeybindingConflicts.conflict(
            for: binding,
            in: bindings,
            distinguishingSides: appWide.modifierSides
        ), !standsDown(conflict) {
            keybindingWarning = formatConflicts(list)
        } else if list.isEmpty {
            keybindingWarning = nil
        } else if keybindingWarning != nil {
            keybindingWarning = formatConflicts(list)
        }
    }

    /// Updates conflict banner for whole configuration on batch operations.
    func warnIfAnyConflict() {
        let list = actionableConflicts()
        keybindingWarning =
            list.isEmpty ? nil : formatConflicts(list)
    }

    /// Localized keybinding name lookup (`KeybindingCatalog`, #96).
    /// A side of a conflict, named as its row names it (#2116).
    private func name(_ binding: KeyBinding) -> String {
        KeybindingCatalog.localizedName(of: binding, config: config)
    }

    /// Formats single conflict sentence or bulleted list.
    private func formatConflicts(
        _ conflicts: [Conflict]
    ) -> String? {
        guard let only = conflicts.first else { return nil }
        // ONE live read for the whole banner (#1126): the set is
        // machine state, and a read per conflict is both N+1
        // preference copies and a chance for two lines of one
        // banner to disagree.
        let system = systemShortcutState()
        guard conflicts.count > 1 else {
            return sentence(only, system: system)
        }
        let lines = conflicts.map {
            "– \(bulletLine($0, system: system))"
        }
        // The separator lives HERE, not on the translatable
        // string: it was a trailing \n inside the English, and
        // `merge-keys` trims surrounding whitespace off every
        // translation — all eleven locales shipped without it. A
        // structural newline is not copy.
        return L(
            "keybinding.conflict.several",
            "Several shortcuts are conflicting:"
        )
            + "\n"
            + lines.joined(separator: "\n")
    }

    /// Formats single conflict explanation sentence (#9).
    private func sentence(
        _ conflict: Conflict,
        system: SystemShortcutState
    ) -> String {
        switch conflict.target {
        case .unrecognized:
            return L(
                "keybinding.conflict.unrecognized",
                "Shortcut for \"%1$@\" isn't a recognized "
                    + "shortcut.",
                name(conflict.binding)
            )
        case .sideCollapse(let who):
            return L(
                "keybinding.conflict.side_collapse",
                "Shortcut for \"%1$@\" differs from \"%2$@\" only in "
                    + "a modifier's side — only one of the two will "
                    + "fire until %3$@ is on.",
                name(conflict.binding),
                name(who),
                ModifierSidesWords.title
            )
        case .sidesTaken(let takers):
            return L(
                "keybinding.conflict.sides_taken",
                "Shortcut for \"%1$@\" won't work: \"%2$@\" and "
                    + "\"%3$@\" take one side each.",
                name(conflict.binding),
                takerName(takers, 0),
                takerName(takers, 1)
            )
        case .otherBinding(let who):
            return L(
                "keybinding.conflict.other_binding",
                "Shortcut for \"%1$@\" is also bound to "
                    + "\"%2$@\" — only one of the two will "
                    + "fire.",
                name(conflict.binding),
                name(who)
            )
        case .systemShortcut(let shortcut, _):
            // A chord macOS answers first is DEAD, measured
            // (#1126, #1275).
            switch ConflictSeverity.of(
                conflict,
                disabled: system.disabled,
                tapRefused: system.tapRefused
            ) {
            case .dead:
                return L(
                    "keybinding.conflict.system_dead",
                    "Shortcut for \"%1$@\" won't work: macOS "
                        + "answers it first, for \"%2$@\".",
                    name(conflict.binding),
                    shortcut.localizedName
                )
            case .shadowsApps:
                return L(
                    "keybinding.conflict.system_shadows_apps",
                    "Shortcut for \"%1$@\" takes \"%2$@\" away "
                        + "from every app.",
                    name(conflict.binding),
                    shortcut.localizedName
                )
            case .winsFromMacOS:
                return L(
                    "keybinding.conflict.system_wins_macos",
                    "Shortcut for \"%1$@\" takes \"%2$@\" away "
                        + "from macOS.",
                    name(conflict.binding),
                    shortcut.localizedName
                )
            case .firesWithMacOS(_, macOSOn: true):
                return L(
                    "keybinding.conflict.system_both",
                    "Shortcut for \"%1$@\" also runs macOS's "
                        + "\"%2$@\" on each press.",
                    name(conflict.binding),
                    shortcut.localizedName
                )
            case .firesWithMacOS, .dormant, .duplicate, .sideCollapse,
                .sidesTaken,
                .unrecognized, .takesFromMacOS:
                break
            }
            return L(
                "keybinding.conflict.system",
                "Shortcut for \"%1$@\" is conflicting with "
                    + "the macOS shortcut \"%2$@\".",
                name(conflict.binding),
                shortcut.localizedName
            )
        }
    }

    /// The `index`th row taking a side; Core hands at least two.
    private func takerName(_ takers: [KeyBinding], _ index: Int) -> String {
        takers.indices.contains(index) ? name(takers[index]) : ""
    }

    /// Formats bullet point text for individual conflict in list.
    private func bulletLine(
        _ conflict: Conflict,
        system: SystemShortcutState
    ) -> String {
        switch conflict.target {
        case .unrecognized:
            return L(
                "keybinding.conflict.bullet.unrecognized",
                "\"%1$@\" isn't a recognized shortcut",
                name(conflict.binding)
            )
        case .sideCollapse(let who):
            return L(
                "keybinding.conflict.bullet.side_collapse",
                "\"%1$@\" and \"%2$@\" differ only in a modifier's "
                    + "side — only one will fire until %3$@ is on",
                name(conflict.binding),
                name(who),
                ModifierSidesWords.title
            )
        case .sidesTaken(let takers):
            return L(
                "keybinding.conflict.bullet.sides_taken",
                "\"%1$@\" won't work — \"%2$@\" and \"%3$@\" take "
                    + "one side each",
                name(conflict.binding),
                takerName(takers, 0),
                takerName(takers, 1)
            )
        case .otherBinding(let who):
            return L(
                "keybinding.conflict.bullet.with",
                "\"%1$@\" and \"%2$@\" share a shortcut — "
                    + "only one will fire",
                name(conflict.binding),
                name(who)
            )
        case .systemShortcut(let shortcut, _):
            switch ConflictSeverity.of(
                conflict,
                disabled: system.disabled,
                tapRefused: system.tapRefused
            ) {
            case .dead:
                return L(
                    "keybinding.conflict.bullet.system_dead",
                    "\"%1$@\" won't work — macOS answers "
                        + "\"%2$@\" first",
                    name(conflict.binding),
                    shortcut.localizedName
                )
            case .shadowsApps:
                return L(
                    "keybinding.conflict.bullet.system_shadows_apps",
                    "\"%1$@\" takes \"%2$@\" away from every app",
                    name(conflict.binding),
                    shortcut.localizedName
                )
            case .winsFromMacOS:
                return L(
                    "keybinding.conflict.bullet.system_wins_macos",
                    "\"%1$@\" takes \"%2$@\" away from macOS",
                    name(conflict.binding),
                    shortcut.localizedName
                )
            case .firesWithMacOS(_, macOSOn: true):
                return L(
                    "keybinding.conflict.bullet.system_both",
                    "\"%1$@\" also runs macOS's \"%2$@\" on each press",
                    name(conflict.binding),
                    shortcut.localizedName
                )
            case .firesWithMacOS, .dormant, .duplicate, .sideCollapse,
                .sidesTaken,
                .unrecognized, .takesFromMacOS:
                break
            }
            return L(
                "keybinding.conflict.bullet.system",
                "\"%1$@\" with the macOS shortcut \"%2$@\"",
                name(conflict.binding),
                shortcut.localizedName
            )
        }
    }
}
