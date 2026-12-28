import Foundation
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
    ///
    /// `ownRows` is false for a copy of the profile, whose own keys
    /// nobody edited; a key this draft put on a second row is left out
    /// of every Save (#4437).
    func droppingHiddenKeys(
        ownRows: Bool = true,
        _ save: (inout Bool) -> Void
    ) {
        var landed = false
        guard let reach = encodedReach, let stored = layeredReach,
            let page = reachProfile
        else { return save(&landed) }
        // Filed on a copy: a row that stays without a key stays the Lua
        // binding it is (#4431).
        var filed = config
        KeybindingImportClassifier.classify(&filed)
        let drop = stored.droppingHiddenKeys(
            keyPageDraft(of: page),
            filed: filed.layers,
            ownRows: ownRows && reach.pageMoved,
            liveSpaces: Set(config.spaces)
        )
        guard !drop.dropped.isEmpty else { return save(&landed) }
        let before = config.layers
        let edits = reachEdits
        config.layers = drop.layers
        // Its ticks were for the key.
        for id in drop.refused {
            reachEdits.reach[.key]?[id.uuidString] = nil
        }
        for id in drop.leftOut {
            recordRemoval(.key, id.uuidString, .here)
        }
        save(&landed)
        if landed {
            droppedChords = drop.dropped
        } else {
            config.layers = before
            reachEdits.reach[.key] = edits.reach[.key]
            reachEdits.removal[.key] = edits.removal[.key]
        }
    }
}
