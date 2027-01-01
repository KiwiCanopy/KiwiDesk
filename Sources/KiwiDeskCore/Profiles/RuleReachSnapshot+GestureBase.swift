import Foundation

/// The "Shortcuts use" switch over the stored gesture maps (#3444):
/// each layer's shared map moves onto the new base and every
/// profile's override follows it, layer by layer (#3535), as
/// `moveShortcutBase` moves the shortcut files. Laid over the files
/// AHEAD of the row encode.
extension RuleReachSnapshot {
    /// Moves the shared maps onto `base` — save the keys `page` still
    /// binds — and each profile's override after them, then rebuilds
    /// the gesture table over the seeds on `base`. Moving onto the
    /// base the maps already sit on moves nothing. An own gesture of
    /// `editing` goes where the page moved it: left on its old key it
    /// reads as a new one, which a Save shares (#4579).
    mutating func moveGestureBase(
        onto base: ShortcutBase,
        with page: GuiConfig,
        for editing: String?
    ) throws {
        func staying(_ row: LayerGestureKey) -> Bool {
            page.gesture[row.layer][row.key]?.action != nil
        }
        guard gestures.baseTouched.isEmpty,
            gestures.touched.values.allSatisfy(\.isEmpty)
        else { throw LayerPassError.afterRowEncode }
        guard base != gestureShortcutBase else { return }
        let layers = Set(storedGestureBase.layers).union(
            gestures.profiles.flatMap {
                gestures.gestureOverride(for: $0)?.layers ?? []
            }
        )
        var movedBase = LayerGestures()
        var moves: [String: [GestureKey: GestureBaseSwitch.Move]] = [:]
        for layer in layers.union([KeyLayer.defaultName]) {
            let moved = GestureBaseSwitch.move(
                storedGestureBase[layer],
                from: gestureShortcutBase,
                onto: base,
                layer: layer,
                staying: { staying(LayerGestureKey(layer, $0)) }
            )
            movedBase[layer] = moved.map
            moves[layer] = moved.moves
        }
        var overrides: [(profile: String, override: LayerGestures?)] = []
        // A gesture equal to the shared one moves with it (#4299).
        let following = gestures.withoutCopies()
        for profile in gestures.profiles {
            let old = gestures.gestureOverride(for: profile)
            let own = following.gestureOverride(for: profile)
            var new = own?.mapLayers { layer, map in
                let followed = map.following(moves[layer] ?? [:])
                guard profile == editing else { return followed }
                return map.moved(onto: base, over: followed) {
                    !staying(LayerGestureKey(layer, $0))
                        && page.showsGesture(LayerGestureKey(layer, $1))
                }
            }
            for copy in gestures.movedCopies(of: profile, by: moves)
            where new?[copy.key.layer][copy.key.key] == nil {
                new = new ?? LayerGestures()
                new?[copy.key.layer][copy.key.key] = copy.entry
            }
            if new != old { movedGestureProfiles.insert(profile) }
            overrides.append((profile, new.flatMap { $0.isEmpty ? nil : $0 }))
        }
        storedGestureBase = movedBase
        gestureShortcutBase = base
        gestures = .gestures(
            base: movedBase,
            overrides: overrides,
            shortcutBase: base
        )
    }
}
