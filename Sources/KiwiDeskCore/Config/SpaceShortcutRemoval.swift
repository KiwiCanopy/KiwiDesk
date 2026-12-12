import Foundation

/// Taking a gone Space's shortcuts out of the files (#1827): every
/// row whose Lua names one of the Spaces — `focus_space`,
/// `move_to_space`, `move_to_space_and_follow` — in the base
/// layers and in each profile's override, and every gesture run
/// naming one (#3870). Pure; the write is
/// `KiwiCore+SpaceShortcutDrop`'s.
extension Array where Element == KeyLayer {
    /// These layers without a row naming one of `spaces`, and the
    /// combos taken from each layer, by layer name.
    public func removingRows(
        naming spaces: Set<SpaceID>
    ) -> (layers: [KeyLayer], removed: [String: [String]]) {
        var removed: [String: [String]] = [:]
        let layers = map { layer -> KeyLayer in
            let gone = layer.pressBindings.filter { $0.names(spaces) }
            if !gone.isEmpty { removed[layer.name] = gone.map(\.combo) }
            // A sequence keeps its leader and loses the end keys
            // naming a gone Space (#1871): it is no row taken.
            return layer.mappingActions { $0.names(spaces) ? nil : $0 }
        }
        return (layers, removed)
    }
}

extension KeyLayerOverride {
    /// This override without a row naming one of `spaces`, and
    /// without a tombstone for a base row `baseRemoved` took — a
    /// mark with no row under it would remove the next row bound
    /// to that combo. An override of a `baseLayers` layer the drop
    /// emptied goes; a profile's own layer, or one diverging by its
    /// icon, stays. Nil where nothing is left to override.
    public func removingRows(
        naming spaces: Set<SpaceID>,
        baseRemoved: [String: [String]],
        baseLayers: Set<String>
    ) -> KeyLayerOverride? {
        var marks: [String: [String]] = [:]
        for (name, combos) in removed {
            let gone = baseRemoved[name] ?? []
            let kept = combos.filter { mark in
                !gone.contains { Self.sameChord($0, mark) }
            }
            if !kept.isEmpty { marks[name] = kept }
        }
        let kept = zip(layers, layers.removingRows(naming: spaces).layers)
            .filter { before, after in
                before.bindings.isEmpty || !after.bindings.isEmpty
                    || after.icon != nil
                    || !baseLayers.contains(after.name)
            }
            .map(\.1)
        let trimmed = KeyLayerOverride(
            layers: kept,
            removed: marks,
            leftOut: leftOut
        )
        return trimmed.isEmpty ? nil : trimmed
    }

    /// One chord: parsed where both parse, else the same spelling.
    private static func sameChord(_ a: String, _ b: String) -> Bool {
        guard let left = KeyCombo.parse(a), let right = KeyCombo.parse(b)
        else { return a == b }
        return left == right
    }
}

extension KeyBinding {
    /// Whether this row's Lua names one of `spaces`; a sequence
    /// asks each of its end keys (#1871).
    func names(_ spaces: Set<SpaceID>) -> Bool {
        if isSequence {
            return endKeys.contains { $0.binding.names(spaces) }
        }
        return SpaceLuaArg.names(lua, spaces)
    }
}

extension LayerGestures {
    /// These maps without a run naming one of `spaces` (#3870). The
    /// gesture goes dead, never handing its key to a lower layer
    /// (#1827: a press that does nothing beats one that lands
    /// elsewhere): a split loses the arm, that direction unbound;
    /// an entry left with nothing to run turns `.unbound` where
    /// `answersBeneath(layer, key)` says a lower layer would
    /// answer, and goes where none would.
    func removingRuns(
        naming spaces: Set<SpaceID>,
        answersBeneath: (String, GestureKey) -> Bool
    ) -> LayerGestures {
        var out = LayerGestures()
        for layer in layers {
            let map = self[layer]
            var kept = map.mappingRuns {
                SpaceLuaArg.names($0.lua, spaces) ? nil : $0
            }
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
    public func removingRuns(
        naming spaces: Set<SpaceID>,
        over shortcutBase: ShortcutBase
    ) -> LayerGestures {
        removingRuns(naming: spaces) { layer, key in
            GestureSeeds.seeds(on: shortcutBase, layer: layer)[key] != nil
        }
    }

    /// `removingRuns` for a profile's override over `base`, the
    /// base as the same drop left it from `before`, both over the
    /// seeds on `shortcutBase`. A tombstone over a base key the drop
    /// emptied goes too: with nothing under it, it would silence
    /// the next gesture bound there, as a shortcut's mark would.
    func removingRuns(
        naming spaces: Set<SpaceID>,
        overBase base: LayerGestures,
        droppedFrom before: LayerGestures,
        shortcutBase: ShortcutBase
    ) -> LayerGestures {
        let answers = { (layer: String, key: GestureKey) -> Bool in
            let seeds = GestureSeeds.seeds(on: shortcutBase, layer: layer)
            return base[layer].resolved(key, seeds) != nil
        }
        var out = removingRuns(naming: spaces, answersBeneath: answers)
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

    /// Whether a run on any layer names one of `spaces`.
    func names(_ spaces: Set<SpaceID>) -> Bool {
        removingRuns(naming: spaces) { _, _ in false } != self
    }
}
