import KiwiDeskCore

/// The second chord of a built-in action, which no row draws, leaves
/// with a Save of the page's own shortcuts (#4302).
extension SettingsModel {
    /// Runs `save` without the page's hidden chords and names the ones
    /// it dropped (`droppedChords`). `save` sets its flag once the
    /// page's shortcuts are in the profile's file, whatever fails
    /// after; short of that the chords go back into the draft. Only
    /// where the draft's own edits write this profile's shortcuts —
    /// never on load, nor for another page's Save.
    func droppingHiddenKeys(_ save: (inout Bool) -> Void) {
        var landed = false
        guard let reach = encodedReach, reach.pageMoved,
            let stored = layeredReach, let page = reachProfile
        else { return save(&landed) }
        let drop = stored.droppingHiddenKeys(
            config.layers,
            of: page,
            opened: KeyPage.rows(cleanConfig.layers),
            liveSpaces: Set(config.spaces)
        )
        guard !drop.dropped.isEmpty else { return save(&landed) }
        let before = config.layers
        let removals = reachEdits.removal[.key]
        config.layers = drop.layers
        for key in drop.leftOut { recordRemoval(.key, key, .here) }
        save(&landed)
        if landed {
            droppedChords = drop.dropped
        } else {
            config.layers = before
            reachEdits.removal[.key] = removals
        }
    }
}
