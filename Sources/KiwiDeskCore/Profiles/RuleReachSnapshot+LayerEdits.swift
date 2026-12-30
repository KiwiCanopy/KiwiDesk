import Foundation

/// What a layer a page would gain becomes (#2022).
public enum LayerAdmission: Equatable, Sendable {
    /// A layer no file holds: it starts where a new row does.
    case new
    /// A shared layer this profile leaves out: it rejoins it.
    case rejoin
    /// Another profile's own layer by that name: it would merge.
    case clash(String)
    /// A shared layer this STORED page leaves out: it is joined on
    /// the loaded profile's page (owner ruling, #2022).
    case sharedElsewhere
}

/// A layer's delete and rename laid over the stored files, and what a
/// new one's name would do there. Ahead of the row encode, like every
/// layer pass.
extension RuleReachSnapshot {
    /// Deletes layer `name`, and every row switching to it, from
    /// profile `alone`, or with nil from every file holding the layer
    /// or such a row, and the base.
    public mutating func deleteLayer(
        _ name: String,
        from alone: String?
    ) throws {
        let drop = { KeyLayerEdits.deleteLayer(in: $0, named: name) }
        let switchTo = KeyLayerEdits.switchLua(name)
        let reached =
            alone.map { [$0] }
            ?? keyLayers.profiles.filter { profile in
                storedKeyLayers(for: profile).contains {
                    $0.name == name
                        || $0.actionBindings.contains {
                            $0.lua == switchTo
                        }
                }
            }
        try rewriteLayers(
            Dictionary(uniqueKeysWithValues: reached.map { ($0, drop) }),
            base: alone == nil ? drop : nil
        )
        // Every profile on a delete everywhere: one holding the
        // layer's gestures alone too (#3535).
        try dropGestureLayer(
            name,
            profiles: alone.map { [$0] },
            base: alone == nil
        )
    }

    /// Applies every rename of `map`, stored name to new, at once in
    /// each file that holds one.
    public mutating func renameLayers(_ map: [String: String]) throws {
        guard !map.isEmpty else { return }
        let rename = { KeyLayerEdits.renamingLayers($0, map) }
        let holders = keyLayers.profiles.filter { profile in
            storedKeyLayers(for: profile).contains { map[$0.name] != nil }
        }
        let inBase = storedKeyBase.contains { map[$0.name] != nil }
        try rewriteLayers(
            Dictionary(uniqueKeysWithValues: holders.map { ($0, rename) }),
            base: inBase ? rename : nil
        )
        try renameGestureLayers(map)
    }

    /// What adding a layer `name` its page does not have would do.
    /// `editing` is that page's profile, nil for the shared layers
    /// with no profile loaded, and `order` picks the profile a clash
    /// names.
    public func layerAdmission(
        _ name: String,
        editing: String?,
        isLoaded: Bool,
        order: [String]
    ) -> LayerAdmission {
        if let holder = layerAddClash(name, editing: editing, order: order) {
            return .clash(holder)
        }
        guard storedKeyBase.contains(where: { $0.name == name }) else {
            return .new
        }
        return isLoaded ? .rejoin : .sharedElsewhere
    }

    /// The profile whose own layer already takes `name`: a new layer
    /// by that name would merge into it. A shared layer is rejoined
    /// instead, so it never clashes. With no page every profile is
    /// another one (#4371).
    public func layerAddClash(
        _ name: String,
        editing: String?,
        order: [String]
    ) -> String? {
        let table = layerTable
        guard table.base[name] == nil else { return nil }
        return order.filter(table.profiles.contains).first {
            $0 != editing && table.resolved(name, for: $0) != nil
        }
    }
}
