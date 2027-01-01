import KiwiDeskCore
import SwiftUI

/// Builds display rows for uncommitted draft changes.
@MainActor
enum SettingsDiffRowSource {
    static func rows(
        for model: SettingsModel
    ) -> [SettingsDiffRow] {
        let diff = model.draftDiff
        let saved = model.diffBaseline
        var rows: [SettingsDiffRow] = []
        // One control's edges are one row while they agree (#2450),
        // never over an edge the live rows narrate.
        let liveApart = Set(liveKeys(for: model))
            .subtracting(diff.changedSettings)
        // The switch's own moves are its row's alone, held chords too.
        let switched = model.onPageBase(saved)
        for key in SettingKey.summarized(
            diff.changedSettings,
            in: model.config,
            apart: liveApart
        ) {
            let isMoved =
                key == .shortcuts(.layers)
                || key == .shortcuts(.gestureBindings)
            let baseline = isMoved ? switched : saved
            // A key's own readout rows revert through its writer
            // (#792) unless the producer stated a way of their own
            // (#2412); every other row states its own way back.
            rows += SettingsValueReadout.rows(
                for: key,
                old: baseline,
                new: model.config,
                screenOrder: model.screenOrder,
                baseScreenOrder: model.baseScreenOrder,
                lineupRenames: model.lineupRenames,
                spaceRenames: model.replayedSpaces
            ).map {
                var row = $0
                if case .spaceName(let stored, _) = row.revert {
                    row.reach = model.spaceNameReach(stored: stored)
                }
                row.revert =
                    row.revert == .unstated
                    ? model.gestureLayerRevert(row) ?? .census
                    : model.ownedRevert(row.revert)
                return row
            }
        }
        rows = SettingsDiffRowFold.folded(
            rows,
            reach: model.reachDiffRows()
        )
        rows += model.lookReachDiffRows()
        if diff.luaChanged {
            var lua = SettingsDiffRow.note(
                .general(.advancedEditLua),
                label: "init.lua",
                note: L("diff.note.edited", "Edited")
            )
            lua.revert = .lua
            rows.append(lua)
        }
        for orphan in diff.unattributed {
            rows.append(
                SettingsDiffRow.note(
                    .general(.advancedEditLua),
                    instance: orphan,
                    label: orphan,
                    note: L("diff.note.edited", "Edited")
                )
            )
        }
        // Drift the header claims but no config leaf carries
        // (#1197) — ONE list, so the footer's N is still the
        // count of the list it opens.
        rows += driftRows(for: model)
        rows += screenNumberRows(for: model)
        // A Save that ends a session value keeps none (#4398).
        typealias Table = SettingsModel.TilingTable
        let tiling: [(String, SettingKey)] = [
            (Table.tilingStartKey, .behaviour(.tilingStart)),
            (Table.offHidesBordersKey, .behaviour(.tilingOffHidesBorders)),
            (Table.offHidesBarsKey, .behaviour(.tilingOffHidesBars)),
        ]
        let ended = tiling.filter { model.savesStoredTiling($0.0) }
            .map(\.1)
        rows += liveRows(for: model, leaving: diff.changedSettings + ended)
        return lookFolded(rows, for: model)
    }
}
