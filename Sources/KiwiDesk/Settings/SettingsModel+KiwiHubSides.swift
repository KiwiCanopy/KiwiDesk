import KiwiDeskCore

/// KiwiHub's sides as its page edits them (#4166): app-wide, written
/// at once and never through the draft (`LiveSettingNote`).
extension SettingsModel {
    /// Whether the page may write the sides, or why not.
    var kiwiHubSidesReason: ShortcutsGates.InertReason? {
        ShortcutsGates(config: config, guiManaged: guiManaged)
            .inertReason(for: .shortcuts(.kiwiHubSides))
    }

    func isKiwiHubSideOn(_ side: KiwiHubSide) -> Bool {
        core.kiwiHubSides.contains(side)
    }

    /// Turns `side` on or off; the last one stays on.
    func setKiwiHubSide(_ side: KiwiHubSide, on: Bool) {
        var sides = appWide.kiwiHubSides
        guard sides.set(side, on: on) else { return }
        writeKiwiHubSides(sides)
    }

    func reorderKiwiHubSides(_ order: [KiwiHubSide]) {
        guard order != appWide.kiwiHubSides.ordered else { return }
        var sides = appWide.kiwiHubSides
        sides.reorder(order)
        writeKiwiHubSides(sides)
    }

    /// Moves `side` one place, stopping at either end.
    func stepKiwiHubSide(_ side: KiwiHubSide, by offset: Int) {
        var order = appWide.kiwiHubSides.ordered
        guard let from = order.firstIndex(of: side),
            order.indices.contains(from + offset)
        else { return }
        order.swapAt(from, from + offset)
        reorderKiwiHubSides(order)
    }

    private func writeKiwiHubSides(_ sides: KiwiHubSides) {
        guard kiwiHubSidesReason == nil else { return }
        setAppWide { $0.kiwiHubSides = sides }
    }

    /// `rows` with each opener of an off side marked, its shortcut
    /// kept.
    func markingOffSides(_ rows: [NavCommand]) -> [NavCommand] {
        rows.map { row in
            guard core.opensOffKiwiHubSide(row.lua) else { return row }
            var off = row
            off.unavailable = .sideOff
            return off
        }
    }

    /// The hint of a gesture that opens an off side: its one action,
    /// or the one `direction` runs.
    func sideOffHint(
        _ action: GestureAction?,
        toward direction: GestureDirection? = nil
    ) -> String? {
        let run: LuaAction?
        switch action {
        case .run(let whole)? where direction == nil: run = whole
        case .split(let split)?: run = direction.flatMap { split.arms[$0] }
        default: run = nil
        }
        guard let run, core.opensOffKiwiHubSide(run.lua) else {
            return nil
        }
        return ShortcutGap.sideOff.hint
    }

    /// Whether macOS holds this conflict's chord unopposed: an off
    /// side gave it back, so there is nothing to fix (#4166). A clash
    /// with another row stays, since the chord is still reserved.
    func standsDown(_ conflict: Conflict) -> Bool {
        guard case .systemShortcut = conflict.target else { return false }
        return core.opensOffKiwiHubSide(conflict.binding.lua)
    }

    /// A row's verdict on `binding`, the one read every recorder
    /// mount takes, so no row keeps the ⚠ of a chord macOS holds
    /// again (`ConflictRowTreatmentTests` ▸ `oneReading`).
    func conflictReading(
        for binding: KeyBinding,
        in bindings: [KeyBinding],
        system: SystemShortcutState
    ) -> ConflictReading? {
        let sides = appWide.modifierSides
        if let conflict = LayerConflictMemo.conflict(
            for: binding,
            in: bindings,
            sides: sides
        ), standsDown(conflict) {
            return nil
        }
        return ConflictText.reading(
            for: binding,
            in: bindings,
            config: config,
            system: system,
            sides: sides
        )
    }
}
