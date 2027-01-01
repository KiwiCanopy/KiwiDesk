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
    /// delete left it from `before`. Where the base keeps a layer, a
    /// run it gives the profile is turned off in the override, on the
    /// other deleted layers too: the profile may join one again (#4575).
    func removing(
        _ names: Set<String>,
        overBase base: LayerGestures,
        droppedFrom before: LayerGestures,
        shortcutBase: ShortcutBase
    ) -> LayerGestures {
        let names = names.subtracting([KeyLayer.defaultName])
        guard !names.isEmpty else { return self }
        func isGone(_ lua: String, from name: String?) -> Bool {
            KeyLayerEdits.switchTarget(of: lua)
                .map { $0 != name && names.contains($0) } ?? false
        }
        var out = LayerGestures(maps.filter { !names.contains($0.key) })
            .removingRuns(
                overBase: base,
                droppedFrom: before,
                shortcutBase: shortcutBase,
                where: { isGone($0, from: nil) }
            )
        for name in base.layers {
            let held = base[name]
            let kept = held.mappingRuns {
                isGone($0.lua, from: name) ? nil : $0
            }
            for (key, entry) in held.entries
            where kept[key] != entry && self[name][key] == nil {
                out[name][key] = kept[key] ?? .unbound
            }
        }
        return out
    }

    /// A delete of the layers `names` over the shared `base` and a
    /// profile's `own` maps: from the profile alone, or from the base
    /// with it. All at once, so their order decides nothing.
    static func removing(
        _ names: Set<String>,
        base: LayerGestures,
        own: LayerGestures?,
        fromBase: Bool,
        shortcutBase: ShortcutBase
    ) -> (base: LayerGestures, own: LayerGestures?) {
        let left =
            fromBase
            ? names.reduce(base) { $0.removing($1, over: shortcutBase) }
            : base
        let new = (own ?? LayerGestures()).removing(
            names,
            overBase: left,
            droppedFrom: base,
            shortcutBase: shortcutBase
        )
        return (left, new.isEmpty ? nil : new)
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
                    var left = GestureSplit(axes: [:])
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
