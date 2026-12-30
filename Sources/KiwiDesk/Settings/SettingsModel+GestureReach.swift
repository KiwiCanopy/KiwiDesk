import KiwiDeskCore

/// Which profiles a gesture binding reaches (#3225).
extension SettingsModel {
    /// The checklist of a gesture row, keyed by
    /// `LayerGestureKey.spelling`; nil without a checklist.
    func gestureReach(_ key: String) -> RuleReachReading? {
        guard let reach = encodedReach else { return nil }
        return reading(
            reach.gestures,
            key,
            reach.unreadable,
            picked: picked(ReachSubject(family: .gesture, key: key))
        ) { GestureListWords.value($0) }
    }

    /// A row whose new gesture refuses its action loses it: the old
    /// key's pick goes, and its removal is `.here` where another
    /// profile holds the row or its ticks name this one alone.
    func dropGesturePick(_ key: String, shared: Bool) {
        // Reads the ticks, so ahead of dropping them (#4418).
        recordRemoval(.gesture, key, shared ? .here : .everywhere)
        reachEdits.reach[.gesture]?[key] = nil
    }
}

/// A gesture row's re-key on the selected layer (#4010). The row keeps
/// its place and its words; the draft's half is here.
extension SettingsModel {
    /// Moves what `key` binds to `target`, its reach along, and records
    /// no removal, which would strand `key` in a listed profile. True
    /// also where `key` binds nothing yet; false, writing nothing,
    /// where `target` already binds something.
    func rekeyGesture(_ key: GestureKey, to target: GestureKey) -> Bool {
        var map = gestureLayerMap
        guard gestureAction(key) != nil else { return true }
        guard
            GestureListEdits.rekey(
                key,
                to: target,
                in: &map,
                scope: gestureScope
            )
        else { return false }
        // The pick moves while the old key still reads (#3225).
        carryPick(
            .gesture,
            from: gestureReachKey(key),
            to: gestureReachKey(target)
        )
        gestureLayerMap = map
        return true
    }

    enum GestureInputRekey: Equatable {
        /// The action moved along.
        case moved
        /// The new gesture binds nothing: it had no action, or lost one
        /// it can't take.
        case unbound
        /// Another row holds the keys; nothing changed.
        case refused
    }

    /// A new gesture for `key` keeps the keys, and the action only
    /// where `input` takes it. `shared`: another profile holds the row
    /// (`dropGesturePick`).
    func rekeyGestureInput(
        _ key: GestureKey,
        to input: GestureInput,
        shared: Bool
    ) -> GestureInputRekey {
        guard let action = gestureAction(key) else { return .unbound }
        if action.kindFits(input) {
            let target = GestureKey(input, key.chord)
            return rekeyGesture(key, to: target) ? .moved : .refused
        }
        dropGesturePick(gestureReachKey(key), shared: shared)
        GestureListEdits.remove(
            key,
            in: &gestureLayerMap,
            scope: gestureScope
        )
        return .unbound
    }

    /// What `key` binds on the selected layer, nil for a pending row.
    func gestureAction(_ key: GestureKey) -> GestureAction? {
        GestureListEdits.action(
            of: key,
            in: gestureLayerMap,
            scope: gestureScope
        )
    }
}

/// A gesture card's Restore Defaults (#3248 ▸ Ruling), keyed as the
/// gesture reach table keys a binding. The seeds are the default
/// layer's alone, so it restores that layer (#3535).
extension SettingsModel {
    /// `device`'s seeds and the page's map before and after the
    /// card restores them.
    func gestureRestore(
        on device: GestureInput.Device
    ) -> RestoreSeeds<GestureAction> {
        let shortcutBase = config.shortcutBase
        var restored = config.gesture
        GestureListEdits.restoreDefaults(
            on: device,
            in: &restored[KeyLayer.defaultName],
            scope: defaultGestureScope
        )
        var seeds: [String: GestureAction] = [:]
        for (key, action) in defaultGestureScope.seeds
        where key.input.device == device {
            seeds[LayerGestureKey(KeyLayer.defaultName, key).spelling] =
                action
        }
        return RestoreSeeds(
            seeds: seeds,
            before: RuleReachTable<GestureAction>.gestureSeedsUnder(
                config.gesture,
                shortcutBase: shortcutBase
            ),
            after: RuleReachTable<GestureAction>.gestureSeedsUnder(
                restored,
                shortcutBase: shortcutBase
            )
        )
    }

    /// The other profiles that changed one of `device`'s seeded
    /// gestures; empty without a checklist.
    func gestureRestoreChangedElsewhere(
        on device: GestureInput.Device
    ) -> [String] {
        guard let reach = encodedReach, let editing = reachProfile
        else { return [] }
        return reach.gestures.profilesAway(
            from: gestureRestore(on: device).seeds,
            editing: editing
        )
    }

    /// Restores `device`'s seeded gestures as far as `reach` says;
    /// the rows the user added stay.
    func restoreGestureDefaults(
        on device: GestureInput.Device,
        reach: RestoreReach
    ) {
        let restore = gestureRestore(on: device)
        let stored = layeredReach?.gestures
        GestureListEdits.restoreDefaults(
            on: device,
            in: &config.gesture[KeyLayer.defaultName],
            scope: defaultGestureScope
        )
        stageRestore(.gesture, restore, stored: stored, reach: reach)
    }
}
