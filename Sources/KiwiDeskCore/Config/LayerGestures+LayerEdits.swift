/// A keybinding layer's rename and delete over the gesture maps: its own
/// map moves or goes as its keys do (#3535), and so does every gesture
/// that switches to it (#4510), as a shortcut does (`KeyLayerEdits`).
extension LayerGestures {
    public func renaming(_ old: String, to new: String) -> LayerGestures {
        renaming([old: new])
    }

    /// Every rename of `names`, old → new, at once, so a swap or a chain
    /// cannot merge two layers.
    public func renaming(_ names: [String: String]) -> LayerGestures {
        let names = names.filter {
            $0.key != $0.value && $0.key != KeyLayer.defaultName
        }
        guard !names.isEmpty else { return self }
        var out = LayerGestures()
        // The renamed last: one takes the place of a map left behind
        // under its new name.
        for layer in layers.filter({ names[$0] == nil })
            + layers.filter({ names[$0] != nil })
        {
            out[names[layer] ?? layer] = self[layer].mappingRuns {
                guard let to = KeyLayerEdits.switchTarget(of: $0.lua),
                    let new = names[to]
                else { return $0 }
                var run = $0
                run.lua = KeyLayerEdits.switchLua(new)
                return run
            }
        }
        return out
    }

    /// These maps, over the seeds on `shortcutBase` alone, without
    /// `layer`'s and without a run that switches to it: `gui.json`'s
    /// base, or a Settings draft's resolved maps.
    public func removing(
        _ layer: String,
        over shortcutBase: ShortcutBase
    ) -> LayerGestures {
        guard layer != KeyLayer.defaultName else { return self }
        return dropping(layer).removingRuns(over: shortcutBase) {
            KeyLayerEdits.switchTarget(of: $0) == layer
        }
    }

    /// The same for a profile's override over `base`, the base as the
    /// delete left it from `before`. Where the base keeps the layer, a
    /// run it gives the profile is turned off in the override.
    func removing(
        _ layer: String,
        overBase base: LayerGestures,
        droppedFrom before: LayerGestures,
        shortcutBase: ShortcutBase
    ) -> LayerGestures {
        guard layer != KeyLayer.defaultName else { return self }
        func isGone(_ lua: String) -> Bool {
            KeyLayerEdits.switchTarget(of: lua) == layer
        }
        var out = dropping(layer).removingRuns(
            overBase: base,
            droppedFrom: before,
            shortcutBase: shortcutBase,
            where: isGone
        )
        for name in base.layers where name != layer {
            let held = base[name]
            let kept = held.mappingRuns { isGone($0.lua) ? nil : $0 }
            for (key, entry) in held.entries
            where kept[key] != entry && self[name][key] == nil {
                out[name][key] = kept[key] ?? .unbound
            }
        }
        return out
    }

    /// A delete of `layer` over the shared `base` and a profile's `own`
    /// maps: from the profile alone, or from the base with it.
    static func removing(
        _ layer: String,
        base: LayerGestures,
        own: LayerGestures?,
        fromBase: Bool,
        shortcutBase: ShortcutBase
    ) -> (base: LayerGestures, own: LayerGestures?) {
        let left =
            fromBase ? base.removing(layer, over: shortcutBase) : base
        let new = (own ?? LayerGestures()).removing(
            layer,
            overBase: left,
            droppedFrom: base,
            shortcutBase: shortcutBase
        )
        return (left, new.isEmpty ? nil : new)
    }

    /// The same for a Settings draft over `saved`, its maps as the files
    /// have them once the delete is through: a gesture the delete turned
    /// off goes back to its saved entry, so an action the draft had
    /// replaced stays. `rows` names those gestures.
    public func removing(
        _ layer: String,
        over shortcutBase: ShortcutBase,
        backTo saved: LayerGestures
    ) -> (maps: LayerGestures, rows: [LayerGestureKey]) {
        guard layer != KeyLayer.defaultName else { return (self, []) }
        var out = removing(layer, over: shortcutBase)
        var rows: [LayerGestureKey] = []
        for name in layers where name != layer {
            for (key, entry) in self[name].entries
            where entry.action != nil && out[name][key]?.action == nil {
                out[name][key] = saved[name][key]
                rows.append(LayerGestureKey(name, key))
            }
        }
        return (out, rows)
    }

    /// These maps with each gesture on `pages` that switches to `layer`
    /// as `saved`, in the page's layer names, has it, where a delete of
    /// the layer turned it off (`SettingsModel.revertLayer`).
    public func restoringSwitches(
        to layer: String,
        from saved: LayerGestures,
        on pages: [String]
    ) -> LayerGestures {
        func isBack(_ run: LuaAction) -> Bool {
            KeyLayerEdits.switchTarget(of: run.lua) == layer
        }
        var out = self
        for page in Set(pages) {
            for (key, entry) in saved[page].entries {
                let now = out[page][key]?.action
                switch entry.action {
                case .run(let run)? where isBack(run) && now == nil:
                    out[page][key] = entry
                case .split(let split)?:
                    let arms = split.arms.filter { isBack($0.value) }
                    var left = GestureSplit()
                    if case .split(let held)? = now {
                        left = held
                    } else if now != nil || !split.axes.isEmpty {
                        continue
                    }
                    left.arms.merge(arms) { now, _ in now }
                    // An axis the draft gave a family since keeps it.
                    guard !arms.isEmpty,
                        let back = GestureAction.split(normalizing: left)
                    else { continue }
                    out[page][key] = .bound(back)
                default: continue
                }
            }
        }
        return out
    }

    /// Whether a gesture of another layer switches to `layer`.
    public func switches(to layer: String) -> Bool {
        dropping(layer).runs { KeyLayerEdits.switchTarget(of: $0) == layer }
    }

    private func dropping(_ layer: String) -> LayerGestures {
        LayerGestures(maps.filter { $0.key != layer })
    }
}

extension GestureAction {
    /// The layers this action switches to, a direction's included.
    public var layerSwitches: [String] {
        let runs: [LuaAction]
        switch self {
        case .run(let action): runs = [action]
        case .split(let split): runs = Array(split.arms.values)
        case .family, .grab: runs = []
        }
        return runs.compactMap { KeyLayerEdits.switchTarget(of: $0.lua) }
            .sorted()
    }
}
