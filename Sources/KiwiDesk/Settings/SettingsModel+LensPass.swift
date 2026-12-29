import KiwiDeskCore

/// The lens page's crossings over the stored files (#2103 rulings
/// 38, 39), laid by the one layer pass AHEAD of the row encode
/// (#2022): a deleted lens frees every stored chord and mark
/// naming it, a renamed one re-keys them, and an "Applies to" pick
/// rewrites every profile's `lens_reach`.
extension SettingsModel {
    func lensPass(
        _ snapshot: inout RuleReachSnapshot,
        _ edits: LensEdits
    ) throws {
        if !edits.deleted.isEmpty {
            let deleted = edits.deleted
            try snapshot.rewriteLensHolders(naming: deleted) { layers in
                deleted.reduce(layers) {
                    KeybindingCatalog.deleteLens(in: $0, named: $1)
                }
            }
            snapshot.deleteLenses(deleted)
        }
        let renames = edits.renames
        if !renames.isEmpty {
            try snapshot.rewriteLensHolders(
                naming: Array(renames.keys)
            ) {
                LensLuaArg.renamed(in: $0, renames)
            }
            snapshot.renameLenses(renames)
        }
        for (lens, reached) in edits.reach.sorted(by: { $0.key < $1.key }) {
            snapshot.setLensReach(lens, reached: reached)
        }
    }
}
