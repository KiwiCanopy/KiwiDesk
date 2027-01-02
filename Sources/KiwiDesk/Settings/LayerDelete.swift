import Foundation
import KiwiDeskCore

/// A stored layer the draft deleted: how far, and what the user had
/// changed before it, which adding the layer back leaves alone (#4582).
struct LayerDelete: Equatable {
    let removal: RuleRemoval
    /// The layer's name on the page, which a rename may have changed; nil
    /// once a later delete took another layer of that name.
    var page: String?
    /// The saved switches to the layer, rows and end keys, that had left
    /// the page already.
    var rows: Set<UUID> = []
    /// The saved gestures with a switch to it that had changed already, by
    /// their keys in the files.
    var gestures: Set<LayerGestureKey> = []
}

extension SettingsModel {
    /// The record of a delete of the page's layer `page`, ahead of it.
    func layerDelete(of page: String, _ removal: RuleRemoval) -> LayerDelete {
        func switches(_ layers: [KeyLayer]) -> Set<UUID> {
            let switchTo = KeyLayerEdits.switchLua(page)
            return Set(
                layers.flatMap(\.actionBindings)
                    .filter { $0.lua == switchTo }.map(\.id)
            )
        }
        return LayerDelete(
            removal: removal,
            page: page,
            // Not the saved page itself: a switch in another deleted layer
            // left with that one.
            rows: switches(drafted(cleanConfig, reachEdits))
                .subtracting(switches(config.layers)),
            gestures: Set(
                savedSwitches(to: page).filter { !pageHas($0) }
                    .map(\.file)
            )
        )
    }

    /// A saved gesture with a switch to a layer.
    struct SavedSwitch {
        /// Its key in the files, which no edit of the draft changes.
        let file: LayerGestureKey
        /// Its key under the page's layer names, on the page's base.
        let now: LayerGestureKey
        let entry: KiwiDeskCore.GestureEntry
    }

    /// Whether the page still has `saved`, or has it again: not one moved
    /// onto its key, whatever that one runs.
    func pageHas(_ saved: SavedSwitch) -> Bool {
        let row = ReachSubject(family: .gesture, key: saved.now.spelling)
        return config.gesture[saved.now.layer][saved.now.key] == saved.entry
            && reachEdits.origins[row] == nil
            && !reachEdits.origins.values.contains(row)
    }

    /// The saved gestures with a switch to the page's layer `name`.
    func savedSwitches(to name: String) -> [SavedSwitch] {
        let saved = savedGestures()
        let held = storedHeldChords.gestures
        var found: [SavedSwitch] = []
        for layer in cleanConfig.gesture.layers {
            let map = cleanConfig.gesture[layer]
            let moves = GestureBaseSwitch.move(
                map,
                from: cleanConfig.shortcutBase,
                onto: config.shortcutBase,
                layer: layer,
                staying: {
                    ShortcutBase.moved($0, to: config.shortcutBase).map {
                        held[LayerGestureKey(layer, $0)] != nil
                    } ?? false
                }
            ).moves
            let page = reachEdits.pageLayer(of: layer)
            for key in map.entries.keys {
                let now = LayerGestureKey(page, moves[key]?.to ?? key)
                guard let entry = saved[page][now.key],
                    entry.action?.layerSwitches.contains(name) == true
                else { continue }
                found.append(
                    SavedSwitch(
                        file: LayerGestureKey(layer, key),
                        now: now,
                        entry: entry
                    )
                )
            }
        }
        return found
    }

    /// The saved layer whose delete here adding `name` takes back: the
    /// one the page had under that name, else the one saved under it. nil
    /// after the Save, and for a layer the saved page never had.
    func layerToReturn(_ name: String) -> String? {
        let here = reachEdits.deletedLayers.filter {
            $0.value.removal == .here
        }
        guard
            let stored = here.first(where: { $0.value.page == name })?.key
                ?? here.keys.first(where: { $0 == name }),
            cleanConfig.layers.contains(where: { $0.name == stored }),
            stored == name
                || !config.layers.contains(where: { $0.name == stored })
        else { return nil }
        return stored
    }
}
