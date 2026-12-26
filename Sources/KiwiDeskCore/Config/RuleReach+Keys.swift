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
        var entries: [String: [String: String?]] = [:]
        for (profile, override) in overrides {
            let own = combos(override?.resolved(onto: base) ?? base)
            var entry: [String: String?] = [:]
            for (key, combo) in own where shared[key] != combo {
                entry[key] = combo
            }
            // A row kept for its own words follows the shared chord,
            // so a move of it has to reach this file (#4299).
            for layer in override?.layers ?? [] {
                for (key, row) in keyedRows(layer)
                where shared[key] == value(of: row) && own[key] == shared[key]
                {
                    entry[key] = shared[key]
                }
            }
            for key in shared.keys where own[key] == nil {
                entry.updateValue(nil, forKey: key)
            }
            entries[profile] = entry
        }
        return Self(
            base: shared,
            entries: entries,
            profiles: overrides.map(\.profile)
        )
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
        return keyIDs.filter {
            $0 != key && Self.keyParts($0).layer == layer
        }
    }

    /// Every action the table names, sorted: what `rivals(of:)` and
    /// `KeyRivals` both walk (#2783).
    var keyIDs: [String] {
        Set(base.keys).union(entries.values.flatMap(\.keys)).sorted()
    }

    /// The key `profile` binds to `key`'s chord instead, if any —
    /// the one ticking would take the chord from. Pages ask the
    /// `KeyRivals` index; this scan is its oracle (`KeyRivalsTests`).
    public func rival(of key: String, for profile: String, combo: String)
        -> String?
    {
        rivals(of: key).first {
            Self.holdsChord($0, resolved($0, for: profile), combo)
        }
    }

    /// `profile`'s override: its stored one resolved onto the NEW
    /// base, the touched keys rewritten, diffed back through the
    /// override primitive. `storedBase` is the base `original` was
    /// read over: with it, a further chord the profile gives a shared
    /// action stays where the shared one alone changed (#4299).
    public func keyLayerOverride(
        for profile: String,
        original: KeyLayerOverride?,
        storedBase: [KeyLayer] = [],
        newBase: [KeyLayer],
        templates: [String: KeyBinding]
    ) -> KeyLayerOverride? {
        let keys = touched[profile] ?? []
        guard !keys.isEmpty else { return original }
        var desired = original?.resolved(onto: newBase) ?? newBase
        let followed = Self.combos(storedBase)
        var further: [(key: String, row: KeyBinding)] = []
        for key in keys.sorted() {
            if resolved(key, for: profile) == base[key] {
                further += Self.further(key, followed[key], in: original)
            }
            var template = templates[key]
            // The shared row's template, over a row this profile words
            // for itself: the words stay (#4299).
            if let own = original.flatMap({ Self.row(key, in: $0.layers) }),
                template?.meta == Self.row(key, in: newBase)?.meta
            {
                template?.meta = own.meta
            }
            Self.set(&desired, key, resolved(key, for: profile), template)
        }
        for (key, row) in further {
            Self.add(row, of: key, to: &desired)
        }
        restoreShared(
            &desired,
            for: profile,
            from: newBase,
            except: keys,
            leftOut: original?.removed ?? [:]
        )
        return KeyLayerOverride.diff(base: newBase, edited: desired)
    }

    /// Puts back a shared row `profile` resolves whose chord one of its
    /// own rows held in the file and has now given up (#4299).
    private func restoreShared(
        _ desired: inout [KeyLayer],
        for profile: String,
        from base: [KeyLayer],
        except written: Set<String>,
        leftOut: [String: [String]]
    ) {
        for layer in base {
            for (key, row) in Self.keyedRows(layer)
            where !written.contains(key) && follows(key, profile)
                && !(leftOut[layer.name] ?? []).contains(row.combo)
            {
                Self.add(row, of: key, to: &desired)
            }
        }
    }

    /// The chords `original` gives `key` beside a row on `followed`,
    /// the shared one. A sequence has its leader alone.
    private static func further(
        _ key: String,
        _ followed: String?,
        in original: KeyLayerOverride?
    ) -> [(key: String, row: KeyBinding)] {
        guard let followed, leader(of: key) == nil else { return [] }
        let own = (original?.layers ?? []).flatMap(keyedRows)
            .filter { $0.key == key }
        guard own.contains(where: { value(of: $0.row) == followed })
        else { return [] }
        return own.filter { value(of: $0.row) != followed }
    }

    /// Adds `row` to `key`'s layer where nothing holds its chord.
    private static func add(
        _ row: KeyBinding,
        of key: String,
        to layers: inout [KeyLayer]
    ) {
        let name = keyParts(key).layer
        guard let at = layers.firstIndex(where: { $0.name == name }),
            !layers[at].bindings.contains(where: { $0.combo == row.combo })
        else { return }
        layers[at].bindings.append(row)
    }

    private static func row(
        _ key: String,
        in layers: [KeyLayer]
    ) -> KeyBinding? {
        layers.lazy.flatMap(keyedRows).first { $0.key == key }?.row
    }

    /// Rewrites `key`'s row in `layers`: removed, then — for a
    /// combo — added from `template`, taking the combo over from
    /// any row bound to it.
    static func set(
        _ layers: inout [KeyLayer],
        _ key: String,
        _ combo: String?,
        _ template: KeyBinding?
    ) {
        setRows(&layers, key, combo.map { [$0] } ?? [], template)
    }

    /// `key`'s rows in `layers` become exactly `combos`, each taking
    /// its combo over from any row bound to it. A sequence key's rows
    /// are its trees, each written whole on its leader.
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
        if let at {
            layers[at].bindings.removeAll { $0.lua == lua && !$0.isSequence }
        }
        guard !combos.isEmpty, let template else { return }
        // Which layers exist where is the layer pass's alone (#2022):
        // a row never makes its layer.
        guard let at else {
            assertionFailure("row \(key) written where its layer is not")
            return
        }
        for combo in combos {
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
