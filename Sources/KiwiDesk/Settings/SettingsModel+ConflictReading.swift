import KiwiDeskCore

/// What a shortcut row says about its chord, the one read every
/// recorder mount takes (`ConflictRowTreatmentTests` ▸ `oneReading`),
/// so no row answers for an off KiwiHub side's chord, which is macOS's
/// and other apps' again (#4166).
extension SettingsModel {
    /// Whether macOS holds this conflict's chord unopposed: an off
    /// side gave it back, so there is nothing to fix. A clash with
    /// another row stays, since the chord is still reserved.
    func standsDown(_ conflict: Conflict) -> Bool {
        guard case .systemShortcut = conflict.target else { return false }
        return core.opensOffKiwiHubSide(conflict.binding.lua)
    }

    /// `binding`'s conflict, unless it stands down.
    func standingConflict(
        for binding: KeyBinding,
        in bindings: [KeyBinding]
    ) -> Conflict? {
        LayerConflictMemo.conflict(
            for: binding,
            in: bindings,
            sides: appWide.modifierSides
        )
        .flatMap { standsDown($0) ? nil : $0 }
    }

    /// The row's tier and its sentence.
    func conflictReading(
        for binding: KeyBinding,
        in bindings: [KeyBinding],
        system: SystemShortcutState
    ) -> ConflictReading? {
        guard standingConflict(for: binding, in: bindings) != nil else {
            return nil
        }
        return ConflictText.reading(
            for: binding,
            in: bindings,
            config: config,
            system: system,
            sides: appWide.modifierSides
        )
    }

    /// The row's narrowing by a sided one, nil where either opens an
    /// off side: that row runs on no side and takes none.
    func sideNarrowing(
        for binding: KeyBinding?,
        in bindings: [KeyBinding]
    ) -> SideNarrowing? {
        guard let binding, !core.opensOffKiwiHubSide(binding.lua),
            let narrowing = SideNarrowing.of(
                binding,
                in: bindings,
                config: config,
                sides: appWide.modifierSides
            ),
            !core.opensOffKiwiHubSide(narrowing.taken.by.lua)
        else { return nil }
        return narrowing
    }
}
