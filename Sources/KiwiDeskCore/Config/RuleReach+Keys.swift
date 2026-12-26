import Foundation

// Shortcuts as a `RuleReachTable` (#1393): a key is one action in
// one layer, its value the combo — or a key sequence, keyed by its
// leader, its value the tree (#3124, `RuleReach+KeySequences`).
// "Left out" is the override's removed combo
// (`KeyLayerOverride.removed`), and a row written into a profile
// takes its combo over from whatever that profile bound there
// (`applyKey`).

extension RuleReachTable where Value == String {
    /// The key of `lua` in `layer`.
    public static func keyID(layer: String, lua: String) -> String {
        layer + "\u{1F}" + lua
    }

    /// The layer and action a key names.
    public static func keyParts(_ key: String) -> (layer: String, lua: String)
    {
        let parts = key.split(
            separator: "\u{1F}",
            maxSplits: 1,
            omittingEmptySubsequences: false
        )
        return (String(parts[0]), parts.count > 1 ? String(parts[1]) : "")
    }

    /// Each key's value per layer — the first row where an action
    /// is bound twice, or a leader opens two sequences.
    public static func combos(_ layers: [KeyLayer]) -> [String: String] {
        var result: [String: String] = [:]
        for layer in layers {
            for (key, row) in keyedRows(layer) where result[key] == nil {
                result[key] = value(of: row)
            }
        }
        return result
    }

    /// Every value each key holds per layer, in row order.
    static func allCombos(_ layers: [KeyLayer]) -> [String: [String]] {
        var result: [String: [String]] = [:]
        for layer in layers {
            for (key, row) in keyedRows(layer) {
                result[key, default: []].append(value(of: row))
            }
        }
        return result
    }

    /// The shortcut family, each profile read through the override
    /// resolution the engine registers.
    public static func keyLayers(
        base: [KeyLayer],
        overrides: [(profile: String, override: KeyLayerOverride?)]
    ) -> Self {
        let shared = combos(base)
        let everyShared = allCombos(base)
        var entries: [String: [String: String?]] = [:]
        var extras: [String: [String: [String]]] = [:]
        // A sequence is one tree per leader.
        let further = everyShared.filter {
            $0.value.count > 1 && !isSequenceKey($0.key)
        }
        var sharedExtras = extras
        for (profile, override) in overrides {
            let own = allCombos(override?.resolved(onto: base) ?? base)
            var entry: [String: String?] = [:]
            // A profile holding the shared value follows it, whatever
            // else it holds (#4302); short of that it files another
            // shared one, as `KeyRowSplit` does for a page.
            for (key, held) in own
            where !held.contains(where: { $0 == shared[key] }) {
                let other = held.first {
                    everyShared[key]?.contains($0) == true
                }
                entry[key] = other ?? held[0]
            }
            for key in shared.keys where own[key] == nil {
                entry.updateValue(nil, forKey: key)
            }
            entries[profile] = entry
            for (key, values) in further {
                let filed = entry[key] ?? shared[key]
                let held = values.filter {
                    $0 != filed && own[key]?.contains($0) == true
                }
                if !held.isEmpty {
                    sharedExtras[profile, default: [:]][key] = held
                }
            }
            extras[profile] = Self.extras(of: override, entry: entry)
        }
        var table = Self(
            base: shared,
            entries: entries,
            profiles: overrides.map(\.profile)
        )
        table.extras = extras.filter { !$0.value.isEmpty }
        table.sharedExtras = sharedExtras
        table.baseExtras = further.mapValues { Array($0.dropFirst()) }
        return table
    }

    /// `apply`, then the takeover: where `key` now holds `value` —
    /// the base, or a profile — another action bound to that combo
    /// in the same layer loses it, recorded in the table so the
    /// pill and its own row see it.
    public mutating func applyKey(
        _ key: String,
        value: String?,
        reach: RuleReach,
        removal: RuleRemoval = .everywhere,
        editing: String
    ) {
        let old = base[key]
        apply(
            key,
            value: value,
            reach: reach,
            removal: removal,
            editing: editing
        )
        if value == nil, base[key] == nil { dropSharedExtras(key) }
        guard let value, !value.isEmpty else { return }
        let ticked: Set<String>
        switch reach {
        case .shared(let joining): ticked = joining
        case .listed(let members): ticked = members
        }
        takeOver(
            key,
            value: value,
            from: old,
            rivals: rivals(of: key),
            ticked: ticked,
            editing: editing,
            chord: Self.chord(of:value:),
            clashes: Self.clashes
        )
    }

    /// The other actions in `key`'s layer — the keys a combo written
    /// for `key` may take its combo from.
    public func rivals(of key: String) -> [String] {
        let layer = Self.keyParts(key).layer
        return allKeys.filter {
            $0 != key && Self.keyParts($0).layer == layer
        }
    }

    /// The key `profile` binds to `key`'s chord instead, if any —
    /// the one ticking would take the chord from. Pages ask the
    /// `KeyRivals` index; this scan is its oracle (`KeyRivalsTests`).
    public func rival(of key: String, for profile: String, combo: String)
        -> String?
    {
        rivals(of: key).first { rival in
            values(rival, for: profile).contains {
                Self.chord(of: rival, value: $0) == combo
            }
        }
    }

    /// `profile`'s override: its stored one resolved onto the NEW
    /// base, the touched keys rewritten, diffed back through the
    /// override primitive.
    public func keyLayerOverride(
        for profile: String,
        original: KeyLayerOverride?,
        newBase: [KeyLayer],
        templates: [String: KeyBinding]
    ) -> KeyLayerOverride? {
        let keys = touched[profile] ?? []
        guard !keys.isEmpty else { return original }
        var desired = original?.resolved(onto: newBase) ?? newBase
        for key in keys.sorted() {
            Self.setRows(
                &desired,
                key,
                rows(key, for: profile, in: desired, newBase: newBase),
                templates[key]
            )
        }
        return KeyLayerOverride.diff(base: newBase, edited: desired)
    }

    /// `key`'s rows in `layers` become exactly `combos`: a row on one
    /// of them stays as it is, and a missing one is added from
    /// `template`, taking its combo over from any row bound to it. A
    /// sequence key's rows are its trees, each written whole on its
    /// leader.
    static func setRows(
        _ layers: inout [KeyLayer],
        _ key: String,
        _ combos: [String],
        _ template: KeyBinding?
    ) {
        let (name, lua) = keyParts(key)
        let at = layers.firstIndex { $0.name == name }
        if let leader = leader(of: key) {
            setSequences(&layers, at, leader, combos.compactMap(sequenceTree))
            return
        }
        var missing = combos
        if let at {
            layers[at].bindings.removeAll { row in
                guard row.lua == lua, !row.isSequence else { return false }
                guard let kept = missing.firstIndex(of: row.combo)
                else { return true }
                missing.remove(at: kept)
                return false
            }
        }
        guard !missing.isEmpty, let template else { return }
        // Which layers exist where is the layer pass's alone (#2022):
        // a row never makes its layer.
        guard let at else {
            assertionFailure("row \(key) written where its layer is not")
            return
        }
        for combo in missing {
            var row = template
            row.combo = combo
            row.lua = lua
            if !combo.isEmpty {
                layers[at].bindings.removeAll { $0.combo == combo }
            }
            layers[at].bindings.append(row)
        }
    }

    /// Whether two layer lists carry the same shortcuts — names,
    /// icons and each row's combo and action, in order. Label and
    /// kind are presentation the import classifier rewrites.
    public static func sameShortcuts(_ a: [KeyLayer], _ b: [KeyLayer]) -> Bool
    {
        func shape(_ layers: [KeyLayer]) -> [[String]] {
            layers.map { layer in
                [layer.name, layer.icon ?? ""]
                    // What a row says of itself is stored too
                    // (#2544): a changed description is a write.
                    // A sequence's whole tree is its row (#1871).
                    + layer.bindings.map(\.shortcutShape)
            }
        }
        return shape(a) == shape(b)
    }

    /// Each stored row, keyed as the key table keys it, for a row
    /// the save must write into a file that lacks it.
    public static func collectTemplates(
        _ layers: [KeyLayer],
        into templates: inout [String: KeyBinding]
    ) {
        for layer in layers {
            for (key, row) in keyedRows(layer) where templates[key] == nil {
                templates[key] = row
            }
        }
    }
}
