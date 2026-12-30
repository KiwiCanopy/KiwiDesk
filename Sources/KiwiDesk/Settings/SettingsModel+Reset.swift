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
        // Core stored the follow switch off (#4186); the reload
        // shows it.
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
        let before = config.layers[index].bindings
        config.layers[index].bindings = restoredDefaultRows(before)
        droppedChords = []
        stageShortcutRestore(restore, over: before, reach: reach)
    }

    /// The default layer's rows once restored
    /// (`ShortcutRestore.rows`).
    func restoredDefaultRows(_ rows: [KeyBinding]) -> [KeyBinding] {
        ShortcutRestore.rows(
            rows,
            over: shippedDefaults(on: config.shortcutBase),
            orphans: orphanLuaInDefaultLayer
        )
    }

    /// The seed for this config on `base`, the last-app row on the
    /// chord the page keeps (#4096).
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
        ShortcutRestore(
            base: base,
            switcher: switcher,
            undoKey: core.layoutUndoKey,
            desktops: desktops.bindable
        ).seed(spaces: spaces, resizeStep: resizeStep)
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

    /// Count of custom shortcuts displaced by restoring defaults.
    var shortcutsTheResetWouldDiscard: Int {
        guard
            let layer = config.layers.first(where: {
                $0.name == KeyLayer.defaultName
            })
        else { return 0 }
        let shipped = shippedDefaults(on: config.shortcutBase)
        let orphans = orphanLuaInDefaultLayer
        return layer.bindings.filter {
            ShortcutRestore.displaces($0, shipped, orphans: orphans)
        }
        .count
    }
}
