import Foundation
import KiwiDeskCore

/// Reset escape hatches for SettingsModel (#634, #1096).
extension SettingsModel {
    /// Tier 1: discards saved multi-monitor snapshot.
    func discardSavedArrangement() {
        core.discardSavedArrangement()
    }

    /// Tier 2: resets core state and reloads freshly seeded configuration.
    /// `trash` has no default, as Core's (`KiwiCore.moveToTrash`).
    func resetAllSettings(trash: (URL) throws -> Void) {
        core.withUserMotion {
            core.resetAllSettings(trash: trash)
        }
        // The reset stopped following; the switch says so (#2324).
        SyncFolderLocation.storeFollows(false, in: preferences)
        reload()
    }

    /// Resets default-layer shortcuts to what a fresh install
    /// would seed for THIS config (#1096) — derived from the live
    /// `spaces` and `resizeStep`, never a snapshot. Scoped to the
    /// default layer — the one the seed authors; a GUI-created
    /// layer's chrome rows (`appChromeRows`) are seeded at its
    /// creation and are the user's after that.
    /// `reach` says how far the Save writes it (#3248): the edited
    /// profile alone, or every profile's seeded rows.
    func resetShortcutsToDefaults(reach: RestoreReach) {
        guard
            let index = config.layers.firstIndex(where: {
                $0.name == KeyLayer.defaultName
            }),
            let restore = shortcutRestore
        else { return }
        let stored = layeredReach?.keyLayers
        config.layers[index].bindings = restoredDefaultRows(
            config.layers[index].bindings
        )
        droppedChords = []
        stageRestore(.key, restore, stored: stored, reach: reach)
    }

    /// The default layer's rows once restored: the seed, then the
    /// rows of the user's that outlive it.
    func restoredDefaultRows(_ rows: [KeyBinding]) -> [KeyBinding] {
        let shipped = shippedDefaults(on: config.shortcutBase)
        let orphanLua = orphanLuaInDefaultLayer
        return shipped
            + rows.filter {
                Self.survivesReset($0, against: shipped, orphans: orphanLua)
            }
    }

    /// The seed for this config on `base`, the Desktop tier
    /// included for the Desktops this Mac has now (#2460), the
    /// last-app row on the chord the page keeps (#4096).
    func shippedDefaults(on base: ShortcutBase) -> [KeyBinding] {
        shippedDefaults(
            on: base,
            spaces: config.spaces,
            resizeStep: config.settings.resizeStep,
            switcher: restoredSwitcherChord
        )
    }

    /// The seed for a setup of `spaces` and `resizeStep` on `base`:
    /// another profile's own seed, which a restore across profiles
    /// compares with the page's (#3248), its last-app row on the
    /// page's `switcher` chord too.
    func shippedDefaults(
        on base: ShortcutBase,
        spaces: [SpaceID],
        resizeStep: CGFloat,
        switcher: SwitcherChord
    ) -> [KeyBinding] {
        DefaultKeybindings.bindings(
            spaces: spaces,
            resizeStep: Int(resizeStep),
            base: base,
            undoKey: core.layoutUndoKey
        )
        .map { row in
            guard row.lua == KiwiHubSide.lastAppLua else { return row }
            var kept = row
            kept.combo = switcher.combo
            return kept
        }
            + desktops.bindable.compactMap {
                DefaultKeybindings.desktopRow($0, base: base)
            }
    }

    /// The live Spaces the page's per-Space shortcut rows add
    /// after the profile's (#1827): temporary, then held. The
    /// live page only — a stored profile is another arrangement.
    var liveOnlyShortcutSpaces: [LiveOnlySpace] {
        editingStoredProfile ? [] : liveOnlySpaces.shortcutOrder
    }

    /// Inactive Space shortcut Lua in default layer (#820, #92).
    var orphanLuaInDefaultLayer: Set<String> {
        guard
            let layer = config.layers.first(where: {
                $0.name == KeyLayer.defaultName
            })
        else { return [] }
        let reachable = liveOnlyShortcutSpaces.shortcutSpaces(
            after: config.spaces
        )
        return Set(
            OrphanedShortcuts.commands(
                bindings: layer.bindings,
                spaces: reachable,
                layers: config.layers.map(\.name),
                lineups: shortcutLineups.map(\.name)
            )
            .map(\.lua)
        )
    }

    /// Count of default shortcuts restored by reset.
    var shortcutsTheResetWouldRestore: Int {
        guard
            let layer = config.layers.first(where: {
                $0.name == KeyLayer.defaultName
            })
        else { return 0 }
        let have = Set(
            layer.bindings.map { "\($0.combo)\u{1F}\($0.lua)" }
        )
        return shippedDefaults(on: config.shortcutBase).filter {
            !have.contains("\($0.combo)\u{1F}\($0.lua)")
        }
        .count
    }

    /// True if default layer differs from shipped defaults.
    var hasDefaultsToRestore: Bool {
        shortcutsTheResetWouldRestore > 0
            || shortcutsTheResetWouldDiscard > 0
    }

    /// Does `row` outlive a reset? Only rows the SEED authors are
    /// replaced (owner ruling) — a launcher, or a Desktop row other
    /// than Go to Desktop, the user invented is not a "customised
    /// default". Two ways a row
    /// is the seed's, and both must go: its Lua is a shipped verb
    /// (leaving it doubles the verb), or its COMBO is a shipped
    /// chord (the seed reclaims that key — leaving the row puts
    /// two bindings on it). Combos compare through `KeyCombo`, the
    /// identity `digitTopUp` uses.
    private static func survivesReset(
        _ row: KeyBinding,
        against shipped: [KeyBinding],
        orphans: Set<String>
    ) -> Bool {
        if isSeedAction(row, shipped) { return false }
        if orphans.contains(row.lua) {
            return false
        }
        guard let combo = KeyCombo.parse(row.combo) else {
            return true
        }
        return !shipped.contains {
            KeyCombo.parse($0.combo) == combo
        }
    }

    /// Whether `row` runs a shipped row's action, of any kind — the
    /// seed replaces it, so neither the reset keeps it nor its
    /// discard count names it (#1807).
    private static func isSeedAction(
        _ row: KeyBinding,
        _ shipped: [KeyBinding]
    ) -> Bool {
        shipped.contains { NavigationChords.sameAction($0, row) }
    }

    /// Count of custom shortcuts displaced by restoring defaults.
    var shortcutsTheResetWouldDiscard: Int {
        guard
            let layer = config.layers.first(where: {
                $0.name == KeyLayer.defaultName
            })
        else { return 0 }
        let shipped = shippedDefaults(on: config.shortcutBase)
        let orphanLua = orphanLuaInDefaultLayer
        return layer.bindings.filter { row in
            if Self.isSeedAction(row, shipped) { return false }
            if orphanLua.contains(row.lua) { return false }
            guard let combo = KeyCombo.parse(row.combo) else {
                return false
            }
            return shipped.contains {
                KeyCombo.parse($0.combo) == combo
            }
        }
        .count
    }
}
