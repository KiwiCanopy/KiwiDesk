/// Taking runs out of the gesture maps, for a Space (#3870) or a layer
/// (#4510) that is gone.
extension LayerGestures {
    /// These maps without the runs whose Lua is `gone`. The gesture goes
    /// dead, never handing its key to a lower layer (#1827: a press that
    /// does nothing beats one that lands elsewhere): a split loses the
    /// arm, that direction unbound; an entry left with nothing to run
    /// turns `.unbound` where `answersBeneath(layer, key)` says a lower
    /// layer would answer, and goes where none would.
    private func removingRuns(
        answersBeneath: (String, GestureKey) -> Bool,
        where gone: (String) -> Bool
    ) -> LayerGestures {
        var out = LayerGestures()
        for layer in layers {
            let map = self[layer]
            var kept = map.mappingRuns { gone($0.lua) ? nil : $0 }
            for key in map.entries.keys
            where kept[key] == nil && answersBeneath(layer, key) {
                kept[key] = .unbound
            }
            out[layer] = kept
        }
        return out
    }

    /// `removingRuns` for maps over the seeds alone: `gui.json`'s
    /// base, or a Settings draft's resolved maps.
    func removingRuns(
        over shortcutBase: ShortcutBase,
        where gone: (String) -> Bool
    ) -> LayerGestures {
        removingRuns(
            answersBeneath: { layer, key in
                GestureSeeds.seeds(on: shortcutBase, layer: layer)[key] != nil
            },
            where: gone
        )
    }

    /// `removingRuns` for a profile's override over `base`, the
    /// base as the same drop left it from `before`, both over the
    /// seeds on `shortcutBase`. A tombstone over a base key the drop
    /// emptied goes too: with nothing under it, it would silence
    /// the next gesture bound there, as a shortcut's mark would.
    func removingRuns(
        overBase base: LayerGestures,
        droppedFrom before: LayerGestures,
        shortcutBase: ShortcutBase,
        where gone: (String) -> Bool
    ) -> LayerGestures {
        let answers = { (layer: String, key: GestureKey) -> Bool in
            let seeds = GestureSeeds.seeds(on: shortcutBase, layer: layer)
            return base[layer].resolved(key, seeds) != nil
        }
        var out = removingRuns(answersBeneath: answers, where: gone)
        for layer in out.layers {
            for (key, entry) in out[layer].entries
            where entry == .unbound
                && before[layer][key] != base[layer][key]
                && !answers(layer, key)
            {
                out[layer][key] = nil
            }
        }
        return out
    }

    /// Whether a run on any layer is one `wanted` takes.
    func runs(_ wanted: (String) -> Bool) -> Bool {
        removingRuns(answersBeneath: { _, _ in false }, where: wanted) != self
    }
}
