import KiwiDeskCore

/// The shortcut half of `encodeReach`.
extension SettingsModel {
    /// The edited page of shortcuts with the draft's choices, as Core
    /// writes it (`RuleReachSnapshot.encodeKeys`).
    func keyPageDraft(of editing: String) -> KeyPageDraft {
        KeyPageDraft(
            profile: editing,
            isLoaded: reachIsLoaded,
            layers: config.layers,
            opened: cleanConfig.layers,
            picks: reachEdits.keyPicks,
            removals: reachEdits.keyRemovals,
            released: reachEdits.releasedKeys,
            renames: renameReach
        )
    }
}
