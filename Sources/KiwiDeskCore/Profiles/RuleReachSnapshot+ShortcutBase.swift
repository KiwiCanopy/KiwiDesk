import Foundation

/// The "Shortcuts use" switch over the stored shortcut files
/// (#2460): the shared keymap's rows move onto the new base, and
/// every profile follows them, so a row a profile left out stays
/// out there. Laid over the files AHEAD of the row encode, like the
/// layer pass.
extension RuleReachSnapshot {
    /// Moves the base's rows onto `base` — save those `staying`
    /// names by layer — and each profile's override after them
    /// (`KeyLayerOverride.following`), `editing`'s with the rows its
    /// page moved past a holder it leaves out (`moving`), `pageMoved`
    /// says which: a row that is merely gone from its chord is an edit
    /// of the shared one. Moving onto the base the rows are already on
    /// moves nothing, so a second run is inert.
    public mutating func moveShortcutBase(
        onto base: ShortcutBase,
        liveSpaces: Set<SpaceID>,
        editing: String?,
        pageMoved: (ShortcutBaseSwitch.Kept) -> Bool = { _ in false },
        staying: (String, KeyBinding) -> Bool
    ) throws {
        try refuseAfterRowEncode()
        var moves: [String: [String: KeyBinding]] = [:]
        var blocked: [ShortcutBaseSwitch.Kept] = []
        storedKeyBase = storedKeyBase.map { layer in
            let next = ShortcutBaseSwitch.move(
                layer,
                onto: base,
                liveSpaces: liveSpaces
            ) { staying(layer.name, $0) }
            if !next.moves.isEmpty { moves[layer.name] = next.moves }
            blocked += next.blocked
            return next.layer
        }
        guard !moves.isEmpty || !blocked.isEmpty else { return }
        storedKeyOverrides = storedKeyOverrides.mapValues {
            $0.following(moves)
        }
        if let editing {
            storedKeyOverrides[editing] =
                storedKeyOverrides[editing]?.moving(blocked.filter(pageMoved))
        }
        rebuildKeyTable()
    }
}

extension KeyLayerOverride {
    /// This override after its base moved `moves` — per layer, each
    /// moved row by its old chord — so the profile resolves as it
    /// did: a tombstone on an old chord takes the new one; a base
    /// row this override replaced by its old chord is left out at
    /// the new one; and a base row its own row now replaces at the
    /// new chord stays on the old one as the profile's own row. A
    /// layer the override leaves out whole needs nothing.
    public func following(
        _ moves: [String: [String: KeyBinding]]
    ) -> KeyLayerOverride {
        var removed = self.removed
        var layers = self.layers
        for (layer, map) in moves where !leftOut.contains(layer) {
            var gone = removed[layer] ?? []
            let at = layers.firstIndex { $0.name == layer }
            let own = Set(at.map { layers[$0].bindings.map(\.combo) } ?? [])
            var kept: [KeyBinding] = []
            for (old, row) in map.sorted(by: { $0.key < $1.key }) {
                let new = row.combo
                if let index = gone.firstIndex(of: old) {
                    if gone.contains(new) {
                        gone.remove(at: index)
                    } else {
                        gone[index] = new
                    }
                } else if own.contains(old) {
                    if !gone.contains(new) { gone.append(new) }
                } else if own.contains(new) {
                    var stays = row
                    stays.combo = old
                    kept.append(stays)
                }
            }
            removed[layer] = gone
            guard !kept.isEmpty else { continue }
            if let at {
                layers[at].bindings += kept
            } else {
                layers.append(KeyLayer(name: layer, bindings: kept))
            }
        }
        return KeyLayerOverride(
            layers: layers,
            removed: removed,
            leftOut: leftOut
        )
    }

    /// Each shared row that stayed for a holder the page leaves out
    /// moves here all the same, as its own row: its page moved it, and
    /// an edit of the shared one would take the holder's chord in every
    /// profile (#4579). It keeps the shared row's id, by which the page
    /// finds it.
    func moving(_ blocked: [ShortcutBaseSwitch.Kept]) -> KeyLayerOverride {
        var removed = self.removed
        var layers = self.layers
        for stuck in blocked where !leftOut.contains(stuck.layer) {
            let gone = removed[stuck.layer] ?? []
            let at = layers.firstIndex { $0.name == stuck.layer }
            let own = at.map { layers[$0].bindings.map(\.combo) } ?? []
            let chords = [stuck.row.combo, stuck.holder.combo, stuck.target]
            guard gone.contains(stuck.holder.combo),
                !gone.contains(stuck.row.combo),
                !chords.contains(where: own.contains)
            else { continue }
            removed[stuck.layer] = gone + [stuck.row.combo]
            var row = stuck.row
            row.combo = stuck.target
            if let at {
                layers[at].bindings.append(row)
            } else {
                layers.append(KeyLayer(name: stuck.layer, bindings: [row]))
            }
        }
        return KeyLayerOverride(
            layers: layers,
            removed: removed,
            leftOut: leftOut
        )
    }
}
