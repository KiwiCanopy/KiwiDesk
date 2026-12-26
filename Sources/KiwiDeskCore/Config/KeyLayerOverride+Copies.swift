import Foundation

extension KeyLayerOverride {
    /// This override without the rows and icons that only repeat
    /// `base` — no value of the profile's (#4299) — or itself where
    /// it repeats none; nil when nothing is left. It resolves onto
    /// `base` as this one does, and follows the base when that moves.
    /// Removal alone, never `diff`, which would add left-out marks.
    public func withoutCopies(of base: [KeyLayer]) -> KeyLayerOverride? {
        let kept = KeyLayerOverride(
            layers: layers.compactMap { layer in
                guard
                    let shared = base.first(where: { $0.name == layer.name })
                else { return layer }
                return layer.withoutCopies(
                    of: shared,
                    removed: removed[layer.name] ?? []
                )
            },
            removed: removed,
            leftOut: leftOut
        )
        guard kept != self else { return self }
        return kept.isEmpty ? nil : kept
    }
}

extension KeyLayer {
    /// This override layer less what repeats `shared`; nil when that
    /// is all of it. A chord goes only where every row on it, on both
    /// sides, is the same action in the same words: one the profile
    /// also leaves out in `removed` stands on its own row alone. An
    /// unbound row holds no chord, so it answers for its action only.
    fileprivate func withoutCopies(
        of shared: KeyLayer,
        removed: [String]
    ) -> KeyLayer? {
        func besides(_ row: KeyBinding, in rows: [KeyBinding]) -> [KeyBinding]
        {
            rows.filter {
                $0.combo == row.combo
                    && (!row.combo.isEmpty || $0.sameAction(as: row))
            }
        }
        let rows = bindings.filter { held in
            let theirs = besides(held, in: shared.bindings)
            let repeats =
                !theirs.isEmpty && !removed.contains(held.combo)
                && besides(held, in: bindings).allSatisfy { row in
                    theirs.allSatisfy {
                        $0.sameAction(as: row) && $0.meta == row.meta
                    }
                }
            return !repeats
        }
        let sameIcon = icon != nil && icon == shared.icon
        guard rows.count < bindings.count || sameIcon else { return self }
        let own = sameIcon ? nil : icon
        guard !rows.isEmpty || own != nil else { return nil }
        return KeyLayer(name: name, icon: own, bindings: rows)
    }
}

extension RuleReachSnapshot {
    /// `profile`'s resolved layers as stored.
    public func storedKeyLayers(for profile: String) -> [KeyLayer] {
        storedKeyOverrides[profile]?.resolved(onto: storedKeyBase)
            ?? storedKeyBase
    }

    /// Whether `name`'s shortcut override must be written: a change
    /// reached it, or the shared rows moved under a copy its file
    /// still holds, which would go on answering with the old ones
    /// (#4299).
    public func keyOverrideMoved(_ name: String) -> Bool {
        let stored = storedKeyOverrides[name]
        guard stored == fileKeyOverrides[name] else { return true }
        guard let file = fileKeyCopies[name] else { return false }
        let base = keyBase
        return !file.resolved(onto: base).elementsEqual(
            stored?.resolved(onto: base) ?? base,
            by: Self.sameRows
        )
    }

    /// `withoutCopies`' measure: a copy it would keep beside `other`
    /// has moved, a sequence step's own label included.
    static func sameRows(_ layer: KeyLayer, _ other: KeyLayer)
        -> Bool
    {
        layer.name == other.name && layer.icon == other.icon
            && layer.bindings.elementsEqual(other.bindings) {
                $0.sameAction(as: $1) && $0.meta == $1.meta
            }
    }
}
