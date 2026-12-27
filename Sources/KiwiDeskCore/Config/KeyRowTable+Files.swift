import Foundation

/// The row table read from the files and written back to them. The
/// files keep a left-out row by its chord, so this is the one place a
/// mark crosses between the two.
extension KeyRowTable {
    public init(
        base: [KeyLayer],
        overrides: [(profile: String, override: KeyLayerOverride?)]
    ) {
        profiles = overrides.map(\.profile)
        shared = Self.rows(base)
        marks = [:]
        own = [:]
        layersOut = [:]
        for (profile, override) in overrides {
            read(override, for: profile)
        }
    }

    public static func rows(_ layers: [KeyLayer]) -> [KeyRow] {
        layers.flatMap { layer in
            layer.bindings.map { KeyRow(layer: layer.name, binding: $0) }
        }
    }

    /// Takes `profile`'s rows from `override` over the shared ones. A
    /// left-out chord no shared row is on marks nothing.
    mutating func read(_ override: KeyLayerOverride?, for profile: String) {
        let removed = override?.removed ?? [:]
        marks[profile] = Set(
            shared.filter {
                removed[$0.layer]?.contains($0.binding.combo) == true
            }.map(\.id)
        )
        own[profile] = Self.rows(override?.layers ?? [])
        layersOut[profile] = Set(override?.leftOut ?? [])
    }

    /// The shared rows laid back into the layers of `shells`, which
    /// say which layers there are, in what order and with which icon.
    func baseLayers(_ shells: [KeyLayer]) -> [KeyLayer] {
        shells.map { shell in
            var layer = shell
            layer.bindings =
                shared.filter { $0.layer == shell.name }
                .map(\.binding)
            return layer
        }
    }

    /// The chords `profile` leaves out, by layer: where each shared row
    /// it has a mark on is now.
    func leftOut(by profile: String) -> [String: [String]] {
        Self.chords(of: marks[profile] ?? [], in: shared)
    }

    /// The chords the shared rows `ids` names are on, by layer.
    static func chords(of ids: Set<UUID>, in rows: [KeyRow])
        -> [String: [String]]
    {
        var removed: [String: [String]] = [:]
        for row in rows where ids.contains(row.id) {
            let chord = row.binding.combo
            guard !chord.isEmpty,
                removed[row.layer]?.contains(chord) != true
            else { continue }
            removed[row.layer, default: []].append(chord)
        }
        return removed
    }

    /// `profile`'s override over `base`: its own rows, a mark on the
    /// chord each left-out row has now, and the icons and left-out
    /// layers `original` holds.
    func override(
        for profile: String,
        original: KeyLayerOverride?,
        base: [KeyLayer]
    ) -> KeyLayerOverride? {
        let mine = own[profile] ?? []
        var names = original?.layers.map(\.name) ?? []
        for row in mine where !names.contains(row.layer) {
            names.append(row.layer)
        }
        let layers = names.compactMap { name -> KeyLayer? in
            let rows = mine.filter { $0.layer == name }.map(\.binding)
            let icon = original?.layers.first { $0.name == name }?.icon
            let inBase = base.contains { $0.name == name }
            guard !rows.isEmpty || icon != nil || !inBase else { return nil }
            return KeyLayer(name: name, icon: icon, bindings: rows)
        }
        let over = KeyLayerOverride(
            layers: layers,
            removed: leftOut(by: profile),
            leftOut: original?.leftOut ?? []
        ).withoutCopies(of: base)
        return over?.isEmpty == true ? nil : over
    }
}
