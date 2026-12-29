import Foundation
import KiwiDeskCore

/// How far an import reaches (#4421). It asks no question, so what it
/// replaces it replaces on the page it is made on: every other profile
/// keeps the shortcuts it has until the user ticks it.
extension SettingsModel {
    /// Gives each row the import put another action on an id of its
    /// own, since the id is the old row's in every profile, and answers
    /// the rows the import placed. A row overwritten by one of the
    /// `dropped` is back, and a row the import brings back unchanged is
    /// the opened one again.
    func splittingImported(
        _ updated: inout GuiConfig,
        dropping dropped: [NavigationChords.Dropped]
    ) -> [KeyRow] {
        let shown = Set(config.layers.flatMap(\.bindings).map(\.id))
        var placed: [KeyRow] = []
        for at in updated.layers.indices {
            let name = updated.layers[at].name
            let page = Self.bindings(of: name, in: config)
            var gone = Self.bindings(
                of: savedLayerName(name),
                in: cleanConfig
            ).filter { !shown.contains($0.id) }
            var rows = updated.layers[at].bindings
            // Rows the import brought; an older second key is none.
            let brought = rows.filter { row in
                page.first { $0.id == row.id }
                    .map { !Self.isRefreshed($0, by: row) } ?? true
            }
            for (place, was) in page.enumerated()
            where dropped.contains(where: {
                // Laid over it, not the row itself as a second key.
                $0.dropped.id == was.id
                    && !Self.isRefreshed(was, by: $0.dropped)
            })
                && !brought.contains(where: { Self.isRefreshed(was, by: $0) })
            {
                rows.insert(was, at: min(place, rows.count))
            }
            for row in rows.indices {
                let was = page.first { $0.id == rows[row].id }
                if let was, Self.isRefreshed(was, by: rows[row]) { continue }
                if let same = gone.firstIndex(where: {
                    $0.sameAction(as: rows[row])
                }) {
                    rows[row].id = gone.remove(at: same).id
                    reachEdits.dropRows([rows[row].id])
                    continue
                }
                if was != nil { rows[row].id = UUID() }
                placed.append(KeyRow(layer: name, binding: rows[row]))
            }
            updated.layers[at].bindings = rows
        }
        return placed
    }

    private static func bindings(of layer: String, in config: GuiConfig)
        -> [KeyBinding]
    {
        config.layers.first { $0.name == layer }?.bindings ?? []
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
    /// on: a row that is gone left this page alone, and a placed row is
    /// this page's own where a shortcut another profile still has
    /// stands against it.
    func recordImported(_ placed: [KeyRow], over before: GuiConfig) {
        guard let editing = reachProfile, let stored = layeredReach
        else { return }
        let others = stored.keyLayers.profiles.filter { $0 != editing }
        // Nobody else to keep a key for: the shared rows change.
        guard !others.isEmpty else { return }
        let kept = Set(config.layers.flatMap(\.bindings).map(\.id))
        for row in before.layers.flatMap(\.bindings)
        where !kept.contains(row.id) {
            reachEdits.reach[.key]?[row.id.uuidString] = nil
            if wasOpened(row.id) {
                recordRemoval(.key, row.id.uuidString, .here)
            }
        }
        // A stored page's new row is its own already.
        guard reachIsLoaded, !placed.isEmpty else { return }
        for row in placed {
            reachEdits.reach[.key, default: [:]][row.id.uuidString] =
                .listed([editing])
        }
        // What the others have once this draft, import and all, is saved.
        guard let table = encodedReach?.keyLayers else { return }
        let ids = Set(placed.map(\.id))
        let held = others.flatMap(table.rows(for:)).filter {
            !ids.contains($0.id)
        }
        for row in placed
        where !held.contains(where: { $0.standsAgainst(row) }) {
            reachEdits.reach[.key]?[row.id.uuidString] = nil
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
