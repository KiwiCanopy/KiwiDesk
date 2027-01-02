import Foundation

/// A keybinding layer's rename or delete over the stored gesture
/// maps (#3535): in the shared base and in each profile's override the
/// layer's map moves with its name, or leaves with it, and a gesture
/// that switches to it follows (#4510), as the layer pass moves the
/// shortcut files. Laid over the files AHEAD of the row encode.
extension RuleReachSnapshot {
    /// Every layer `map` names renamed at once.
    public mutating func renameGestureLayers(
        _ map: [String: String]
    ) throws {
        try rewriteGestureLayers(base: storedGestureBase.renaming(map)) {
            $1?.renaming(map)
        }
    }

    /// `layers` deleted from `profiles`' overrides alone, or with nil
    /// from every profile and the shared base. A gesture map is not
    /// gated by layer membership, so nil means every profile file, not
    /// the layer's holders. `trashed` stay as `deleteLayers` says.
    public mutating func dropGestureLayers(
        _ layers: Set<String>,
        profiles: [String]?,
        leaving trashed: Set<LayerGestureKey> = []
    ) throws {
        func left(_ own: LayerGestures?)
            -> (base: LayerGestures, own: LayerGestures?)
        {
            LayerGestures.removing(
                layers,
                base: storedGestureBase,
                own: own,
                fromBase: profiles == nil,
                shortcutBase: gestureShortcutBase
            )
        }
        var overrides: [String: LayerGestures?] = [:]
        for name in profiles ?? gestures.profiles {
            let own = gestures.gestureOverride(for: name)
            var new = left(own).own
            for row in trashed where !layers.contains(row.layer) {
                new = new ?? LayerGestures()
                new?[row.layer][row.key] = own?[row.layer][row.key]
            }
            overrides[name] = .some(new)
        }
        try rewriteGestureLayers(base: left(nil).base) { name, own in
            overrides[name] ?? own
        }
    }

    /// The shared gestures that switch to `layer`, which the base no
    /// longer has, leave it too, as the shortcuts do: a new profile
    /// would get them without the layer (#4574). Each profile keeps what
    /// it runs, as its own. The layer's own map stays shared, for a
    /// profile that joins later.
    mutating func unshareGestureSwitches(to layer: String) throws {
        let was = storedGestureBase
        var left = was.removing(layer, over: gestureShortcutBase)
        left[layer] = was[layer]
        guard left != was else { return }
        try rewriteGestureLayers(base: left) { _, own in
            var out = own ?? LayerGestures()
            for name in was.layers {
                for (key, entry) in was[name].entries
                where left[name][key] != entry && out[name][key] == nil {
                    out[name][key] = entry
                }
            }
            return out
        }
    }

    /// The shared base replaced by `newBase`, and each profile's
    /// override passed through `transform`.
    private mutating func rewriteGestureLayers(
        base newBase: LayerGestures,
        _ transform: (String, LayerGestures?) -> LayerGestures?
    ) throws {
        guard gestures.baseTouched.isEmpty,
            gestures.touched.values.allSatisfy(\.isEmpty)
        else { throw LayerPassError.afterRowEncode }
        var overrides: [(profile: String, override: LayerGestures?)] = []
        for profile in gestures.profiles {
            let old = gestures.gestureOverride(for: profile)
            let new = transform(profile, old)
            if new != old { movedGestureProfiles.insert(profile) }
            overrides.append(
                (profile, new.flatMap { $0.isEmpty ? nil : $0 })
            )
        }
        storedGestureBase = newBase
        gestures = .gestures(
            base: newBase,
            overrides: overrides,
            shortcutBase: gestureShortcutBase
        )
    }
}
