import Foundation
import KiwiDeskCore

/// How far an import reaches (#4421). It asks no question, so what it
/// replaces it replaces on the page it is made on: every other profile
/// keeps the shortcuts it has until the user ticks it.
extension SettingsModel {
    /// Gives each row the import put another action on an id of its
    /// own, since the id is the old row's in every profile, and answers
    /// the rows the import placed.
    func splittingImported(
        _ updated: inout GuiConfig,
        from page: GuiConfig
    ) -> [KeyRow] {
        let old = page.layers.flatMap(\.bindings)
            .reduce(into: [UUID: KeyBinding]()) { $0[$1.id] = $1 }
        var placed: [KeyRow] = []
        for at in updated.layers.indices {
            updated.layers[at].bindings = updated.layers[at].bindings.map {
                var row = $0
                if let was = old[row.id] {
                    guard !Self.isRefreshed(was, by: row) else { return row }
                    row.id = UUID()
                }
                placed.append(
                    KeyRow(layer: updated.layers[at].name, binding: row)
                )
                return row
            }
        }
        return placed
    }

    /// Whether the import brought the row it found; a sequence's keys
    /// are its action.
    private static func isRefreshed(_ old: KeyBinding, by new: KeyBinding)
        -> Bool
    {
        guard !old.isSequence, !new.isSequence else {
            return old.sameAction(as: new)
        }
        return NavigationChords.sameAction(old, new)
    }

    /// Records what the import did to `before`, the page it was made
    /// on: a row that is gone left this page alone, and a placed row
    /// another profile's shortcut stands against is this page's own.
    func recordImported(_ placed: [KeyRow], over before: GuiConfig) {
        guard let editing = reachProfile,
            let table = layeredReach?.keyLayers
        else { return }
        let others = table.profiles.filter { $0 != editing }
        // Nobody else to keep a key for: the shared rows change.
        guard !others.isEmpty else { return }
        let held = others.flatMap(table.rows(for:))
        let kept = Set(config.layers.flatMap(\.bindings).map(\.id))
        for row in before.layers.flatMap(\.bindings)
        where !kept.contains(row.id) {
            reachEdits.reach[.key]?[row.id.uuidString] = nil
            if wasOpened(row.id) {
                recordRemoval(.key, row.id.uuidString, .here)
            }
        }
        // A stored page's new row is its own already.
        guard reachIsLoaded else { return }
        for row in placed where held.contains(where: { $0.standsAgainst(row) })
        {
            reachEdits.reach[.key, default: [:]][row.id.uuidString] =
                .listed([editing])
        }
    }
}

extension KeyRow {
    /// Whether both cannot be shared: one chord for two actions, or two
    /// chords for one. The same row on both sides is no clash.
    fileprivate func standsAgainst(_ other: KeyRow) -> Bool {
        guard layer == other.layer else { return false }
        let isChord =
            !binding.combo.isEmpty
            && KeyCombo.equivalent(binding.combo, other.binding.combo)
        return isChord != (key != nil && key == other.key)
    }
}
