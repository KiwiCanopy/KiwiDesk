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
    /// Deletes the layers `names`, and every row switching to one, from
    /// profile `alone`, or with nil from every file holding such a
    /// layer or row, and the base. `trashed` stay for the row encode: a
    /// trash's answer reaches nobody once `alone` no longer has the row.
    /// A delete from every file leaves none.
    public mutating func deleteLayers(
        _ names: Set<String>,
        from alone: String?,
        leaving trashed: TrashedRows = TrashedRows()
    ) throws {
        guard !names.isEmpty else { return }
        let drop = { layers in
            trashed.restored(
                to: names.reduce(layers) {
                    KeyLayerEdits.deleteLayer(in: $0, named: $1)
                },
                from: layers
            )
        }
        let switches = Set(names.map(KeyLayerEdits.switchLua))
        let reached =
            alone.map { [$0] }
            ?? keyLayers.profiles.filter { profile in
                storedKeyLayers(for: profile).contains {
                    names.contains($0.name)
                        || $0.actionBindings.contains {
                            switches.contains($0.lua)
                        }
                }
            }
        try rewriteLayers(
            Dictionary(uniqueKeysWithValues: reached.map { ($0, drop) }),
            base: alone == nil ? drop : nil
        )
        // Every profile on a delete everywhere: one holding a
        // layer's gestures alone too (#3535).
        try dropGestureLayers(
            names,
            profiles: alone.map { [$0] },
            leaving: trashed.gestures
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

    /// What renaming `editing`'s layer `old` to `new`, a name its page
    /// does not have, would do: only `.new` may go on. No other name is
    /// free, a shared layer's included, which an add joins instead.
    public func layerRenameAdmission(
        _ old: String,
        _ new: String,
        editing: String?,
        isLoaded: Bool,
        order: [String]
    ) -> LayerAdmission {
        if let editing,
            let holder = layerRenameClash(
                old,
                new,
                editing: editing,
                order: order
            )
        {
            return .clash(holder)
        }
        return layerAdmission(
            new,
            editing: editing,
            isLoaded: isLoaded,
            order: order
        )
    }

    /// Who gets the new layer `name` made on `editing`'s page
    /// (`RuleReachTable.defaultReach`).
    public func newLayerMembers(
        _ name: String,
        editing: String,
        isLoaded: Bool
    ) -> (shared: Bool, profiles: Set<String>) {
        let table = layerTable
        switch table.defaultReach(
            of: name,
            editing: editing,
            isLoaded: isLoaded
        ) {
        case .shared: return (true, Set(table.profiles))
        case .listed(let profiles):
            return (false, profiles.union([editing]))
        }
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
    private func layerAddClash(
        _ name: String,
        editing: String?,
        order: [String]
    ) -> String? {
        let table = layerTable
        guard table.base[name] == nil else { return nil }
        return Self.ordered(table.profiles, by: order).first {
            $0 != editing && table.resolved(name, for: $0) != nil
        }
    }

    /// The first other profile the rename of `old` reaches that
    /// already has a layer named `new`. A profile left out of a shared
    /// layer is reached too: its mark follows the rename, which would
    /// merge the layer into one of its own by that name.
    public func layerRenameClash(
        _ old: String,
        _ new: String,
        editing: String,
        order: [String]
    ) -> String? {
        let table = layerTable
        return Self.ordered(table.profiles, by: order).first {
            $0 != editing
                && (table.base[old] != nil
                    || table.resolved(old, for: $0) != nil)
                && table.resolved(new, for: $0) != nil
        }
    }

    /// `profiles` in `order`, one it leaves out last.
    private static func ordered(
        _ profiles: [String],
        by order: [String]
    ) -> [String] {
        order.filter(profiles.contains)
            + profiles.filter { !order.contains($0) }
    }

    /// Gives layer `content` to `members` and to nobody else, and to
    /// the base where it is `shared`; one that has the layer keeps its
    /// own copy. `order` places it (`KeyLayerEdits.insertLayer`).
    public mutating func setLayerMembers(
        _ content: KeyLayer,
        shared: Bool,
        profiles members: Set<String>,
        order: [String]
    ) throws {
        let name = content.name
        let table = layerTable
        let add = {
            KeyLayerEdits.insertLayer(content, into: $0, order: order)
        }
        let drop = { KeyLayerEdits.deleteLayer(in: $0, named: name) }
        var transforms: [String: ([KeyLayer]) -> [KeyLayer]] = [:]
        var leaving: [String] = []
        for profile in table.profiles {
            let has = table.resolved(name, for: profile) != nil
            let wants = members.contains(profile)
            if wants && !has { transforms[profile] = add }
            if !wants && has {
                transforms[profile] = drop
                leaving.append(profile)
            }
        }
        let inBase = table.base[name] != nil
        let base: (([KeyLayer]) -> [KeyLayer])? =
            shared == inBase ? nil : (shared ? add : drop)
        guard !transforms.isEmpty || base != nil else { return }
        try rewriteLayers(transforms, base: base)
        // A profile leaving the layer leaves its gestures there too;
        // the shared base stays for the members (#3535).
        try dropGestureLayers([name], profiles: leaving)
        if inBase, !shared { try unshareGestureSwitches(to: name) }
    }
}
