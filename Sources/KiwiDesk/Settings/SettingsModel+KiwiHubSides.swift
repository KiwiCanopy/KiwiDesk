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

    /// Turns `side` on or off; the last one stays on. Clipboard's
    /// switch is this Mac's own file, never `gui.json` (#4167).
    func setKiwiHubSide(_ side: KiwiHubSide, on: Bool) {
        guard side != .clipboard else {
            switchClipboard(on: on)
            return
        }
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
        return run.flatMap { sideOffHint(lua: $0.lua) }
    }

    /// The hint of a row whose `lua` opens an off side.
    func sideOffHint(lua: String) -> String? {
        core.opensOffKiwiHubSide(lua) ? ShortcutGap.sideOff.hint : nil
    }

    /// A Lua row's hint, by the text its open well started from: per
    /// keystroke the line under the row would move the caret (#2574).
    func luaRowSideOffHint(_ row: KeyBinding) -> String? {
        let open = nav.luaWell.flatMap { $0.id == row.id ? $0.lua : nil }
        return sideOffHint(lua: open ?? row.lua)
    }
}
