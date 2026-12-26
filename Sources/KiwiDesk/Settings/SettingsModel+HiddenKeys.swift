import KiwiDeskCore

/// The second chord of a built-in action, which no row draws, leaves
/// with a Save of the page's own shortcuts (#4302).
extension SettingsModel {
    /// Runs `save` without the page's hidden chords, and names the
    /// ones it dropped (`droppedChords`); a failed Save puts them back.
    /// Only where the draft's own edits write this profile's
    /// shortcuts — never on load, nor for another page's Save.
    func droppingHiddenKeys(_ save: () -> Bool) {
        guard let stored = layeredReach, let page = reachProfile,
            writesOwnShortcuts
        else {
            _ = save()
            return
        }
        let drop = stored.droppingHiddenKeys(
            config.layers,
            of: page,
            liveSpaces: Set(config.spaces)
        )
        guard !drop.dropped.isEmpty else {
            _ = save()
            return
        }
        let before = config.layers
        let removals = reachEdits.removal[.key]
        config.layers = drop.layers
        for key in drop.leftOut { recordRemoval(.key, key, .here) }
        if save() {
            droppedChords = drop.dropped
        } else {
            config.layers = before
            reachEdits.removal[.key] = removals
        }
    }

    private var writesOwnShortcuts: Bool {
        if reachIsLoaded { return pendingReach?.loadedPageMoved == true }
        return !RuleReachTable<String>.sameShortcuts(
            config.layers,
            cleanConfig.layers
        )
    }
}
