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
    /// the layer's holders.
    public mutating func dropGestureLayers(
        _ layers: Set<String>,
        profiles: [String]?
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
            overrides[name] = .some(
                left(gestures.gestureOverride(for: name)).own
            )
        }
        try rewriteGestureLayers(base: left(nil).base) { name, own in
            overrides[name] ?? own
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
