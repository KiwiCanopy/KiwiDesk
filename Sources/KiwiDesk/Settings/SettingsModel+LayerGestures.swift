import KiwiDeskCore

/// The gestures beside a draft's layer edits (#4510): what the files
/// have once the draft's renames and deletes are through, which a
/// gesture goes back to, and the layer edit a gesture row is part of.
extension SettingsModel {
    /// The page's saved gestures on the draft's shortcut base, in the
    /// page's layer names: a deleted layer's, and the switches to it, are
    /// gone. The base goes first, as in `drafted`. One the draft joined
    /// again has the shared gestures, as its shortcut rows are the shared
    /// ones (#4575). Never go back to the saved maps themselves, which may
    /// name a layer the page no longer has. `saved` is the saved page,
    /// `diffBaseline` by default.
    func savedGestures(
        _ edits: RuleReachEdits? = nil,
        of saved: GuiConfig? = nil
    ) -> LayerGestures {
        let edits = edits ?? reachEdits
        var clean = saved ?? diffBaseline
        let deleted = Array(edits.deletedLayers.keys)
        let joined = edits.layers.values.compactMap(\.stored)
            .filter { edits.deletedLayers[$0] != nil }
        let shared = joined.isEmpty ? LayerGestures() : sharedGestures
        for name in joined { clean.gesture[name] = shared[name] }
        clean = clean.onShortcutBase(config.shortcutBase)
        let whole = clean.gesture
        func without(_ names: [String]) -> LayerGestures {
            names.reduce(whole) {
                $0.removing($1, over: clean.shortcutBase)
            }
        }
        clean.gesture = without(deleted)
        for name in joined {
            clean.gesture[name] = without(deleted.filter { $0 != name })[name]
        }
        var names: [String: String] = [:]
        for (page, edit) in edits.layers {
            if let stored = edit.stored { names[stored] = page }
        }
        clean.gesture = clean.gesture.renaming(names)
        return clean.gesture
    }

    /// The files' shared maps under the page's names, as
    /// `takeStoredGestures` gives the page its own.
    private var sharedGestures: LayerGestures {
        guard let stored = ruleReachStored else { return LayerGestures() }
        var names = draftLog.renames
        return Self.taking(
            RuleReachTable<GestureAction>.gestureMap(
                over: stored.gestures.base,
                shortcutBase: stored.gestureShortcutBase
            ),
            renames: &names
        )
    }

    /// `files`, each gesture under the page's names and recorded.
    private static func taking(
        _ files: LayerGestures,
        renames: inout RenameRecord
    ) -> LayerGestures {
        var page = files
        for layer in files.layers {
            for (key, entry) in files[layer].entries {
                page[layer][key] = renames.take(
                    entry,
                    at: LayerGestureKey(layer, key)
                )
            }
        }
        return page
    }

    /// Layer `name`, added again after its delete here, gets what the
    /// layer pass left this profile of its gestures: a row the page
    /// lacked would be trashed for every profile at the Save (#4575).
    func takeStoredGestures(of name: String) {
        guard let editing = reachProfile, let files = layeredReach
        else { return }
        let map = RuleReachTable<GestureAction>.gestureMap(
            over: files.gestures.resolved(for: editing),
            shortcutBase: files.gestureShortcutBase
        )[name]
        let page = Self.taking(
            LayerGestures([name: map]),
            renames: &draftLog.renames
        )
        config.gesture[name] = page[name]
    }

    /// Layer `name`, whose delete is taken back, gets its saved gestures
    /// under the page's names, recorded as its shortcut rows are (#4581).
    func takeSavedGestures(of name: String, _ edits: RuleReachEdits) {
        let files = savedGestures(edits, of: cleanConfig)[name]
        config.gesture[name] =
            Self.taking(
                LayerGestures([name: files]),
                renames: &draftLog.renames
            )[name]
    }

    /// Layer `name` goes out of the draft's gestures, its map and every
    /// switch to it. What that turns off is off in this profile alone:
    /// the files drop the saved switches with the layer
    /// (`RuleReachSnapshot.dropGestureLayers`), and where the draft gave
    /// a gesture a switch they still have the action before it, which no
    /// other profile loses.
    func turnOffGestures(to name: String) {
        let saved = savedGestures()
        let left = config.gesture.removing(name, over: config.shortcutBase)
        for layer in config.gesture.layers where layer != name {
            for (key, entry) in config.gesture[layer].entries
            where entry != saved[layer][key] && entry != left[layer][key] {
                let row = LayerGestureKey(layer, key).spelling
                keepHere(row, isOff: left[layer][key]?.action == nil)
            }
        }
        config.gesture = left
    }

    /// The same for a page's layer that the saved page has not, one the
    /// draft made or joined, where the layer is taken back. The files may
    /// have gestures for it and switches to it all the same. Those stay:
    /// no layer pass drops them, so a Save would read each as a trash.
    func turnOffGestures(toAdded page: String, stored: String?) {
        guard !diffBaseline.layers.contains(where: { $0.name == stored })
        else { return }
        let saved = savedGestures()
        let was = config.gesture
        turnOffGestures(to: page)
        for layer in saved.layers {
            for (key, entry) in saved[layer].entries
            where was[layer][key] == entry {
                config.gesture[layer][key] = entry
            }
        }
        config.gesture[page] = saved[page]
    }

    /// Ahead of the write, since a removal reads the row (#4418).
    private func keepHere(_ row: String, isOff: Bool) {
        guard let editing = reachProfile else { return }
        let subject = ReachSubject(family: .gesture, key: row)
        guard !isOff else {
            // A trash the user answered stands, as the row is no longer
            // the stored rule (`storedRule`).
            recordRemoval(.gesture, row, .here)
            return
        }
        // One direction went; the others stay, here alone too. A row no
        // file has keeps its ticks.
        guard storedRule(of: subject) != nil else { return }
        reachEdits.reach[.gesture, default: [:]][row] =
            ReachPick(reach: .listed([editing]))
    }

    /// Each saved switch to `stored`, a layer whose delete is taken
    /// back, that the delete turned off, save one the draft moved or
    /// trashed.
    func restoreSwitchGestures(to stored: String, _ edits: RuleReachEdits) {
        var saved = savedGestures(edits)
        for layer in saved.layers {
            for key in saved[layer].entries.keys {
                let row = ReachSubject(
                    family: .gesture,
                    key: LayerGestureKey(layer, key).spelling
                )
                if edits.removal[.gesture]?[row.key] != nil
                    || edits.origins.values.contains(row)
                {
                    saved[layer][key] = nil
                }
            }
        }
        config.gesture = config.gesture.restoringSwitches(
            to: stored,
            from: saved,
            on: config.layers.map(\.name)
        )
    }

    /// A gesture that took the place of a switch to `stored`, a layer
    /// whose delete is taken back, stays this profile's own: the others
    /// still have the switch there (#4582). One changed ahead of the
    /// delete, in `changed`, goes to whom the user meant it for.
    func keepGesturesHere(
        over stored: String,
        besides changed: Set<LayerGestureKey>
    ) {
        for saved in savedSwitches(to: stored)
        where !changed.contains(saved.file) {
            let row = saved.now.spelling
            guard let now = config.gesture[saved.now.layer][saved.now.key],
                now.action != nil, now != saved.entry,
                reachEdits.reach[.gesture]?[row] == nil
            else { continue }
            keepHere(row, isOff: false)
        }
    }

    /// A gesture row that changed only because a layer was renamed or
    /// deleted reverts with that layer, as `ownedRevert` rules for a
    /// shortcut; nil for a row of its own change.
    func gestureLayerRevert(_ row: SettingsDiffRow) -> SettingsRowRevert? {
        guard row.key == .shortcuts(.gestureBindings),
            let keys = row.instance.flatMap(GestureRowInstance.init)?.keys
        else { return nil }
        let followed = savedGestures()
        guard
            keys.allSatisfy({
                config.gesture[$0.layer][$0.key] == followed[$0.layer][$0.key]
            })
        else { return nil }
        let was = diffBaseline.onShortcutBase(config.shortcutBase).gesture
        for key in keys {
            var names = [key.layer]
            for maps in [config.gesture, was] {
                names += maps[key.layer][key.key]?.action?.layerSwitches ?? []
            }
            for name in names {
                if let owned = layerEditRevert(name) { return owned }
            }
        }
        return nil
    }

    /// The draft's gestures with its layer edits taken out, for a way
    /// back that puts the layers back whole: one that only followed an
    /// edit is as saved, one of its own change names the saved layers.
    /// A layer the draft made goes through `turnOffGestures` first.
    func gesturesWithoutLayerEdits() -> LayerGestures {
        let was = diffBaseline.onShortcutBase(config.shortcutBase).gesture
        let followed = savedGestures()
        let stored = reachEdits.layers.compactMapValues(\.stored)
        let pages = Dictionary(stored.map { ($1, $0) }) { first, _ in first }
        var out = config.gesture.renaming(stored)
        let layers = followed.layers.map { stored[$0] ?? $0 }
        for layer in Set(was.layers + layers) {
            let page = pages[layer] ?? layer
            let keys = Set(was[layer].entries.keys)
                .union(followed[page].entries.keys)
            for key in keys
            where config.gesture[page][key] == followed[page][key] {
                out[layer][key] = was[layer][key]
            }
        }
        return out
    }
}
