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
        appWide.kiwiHubSides.shown.contains(side)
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

    /// Whether macOS holds this conflict's chord unopposed: an off
    /// side gave it back, so there is nothing to fix (#4166). A clash
    /// with another row stays, since the chord is still reserved.
    func standsDown(_ conflict: Conflict) -> Bool {
        guard case .systemShortcut = conflict.target else { return false }
        return core.opensOffKiwiHubSide(conflict.binding.lua)
    }
}
