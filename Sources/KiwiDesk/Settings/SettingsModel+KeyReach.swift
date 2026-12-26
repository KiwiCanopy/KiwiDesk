import KiwiDeskCore

/// A shortcut row's checklist and trash. An action can have a further
/// key that is one profile's own (#4302), so both ask by the row's
/// value beside its action.
extension SettingsModel {
    /// The checklist of a shortcut row, keyed by
    /// `RuleReachTable.keyID`. `value` is the row's own, which tells
    /// a profile's further key from the one the table files (#4302).
    func keyReach(_ key: String, value: String? = nil) -> RuleReachReading? {
        guard let reach = encodedReach, let editing = reachProfile
        else { return nil }
        let own = reach.keyLayers.extras[editing]?[key] ?? []
        let filed = reach.keyLayers.resolved(key, for: editing)
        let isOwn = value.map(own.contains) ?? false
        if isOwn, filed != nil || own.count > 1 {
            return extraKeyReading(reach, editing: editing)
        }
        // A further shared key reads as its own row, whatever the first
        // one does (#4312).
        let further = value.flatMap { value in
            isOwn || value == reach.keyLayers.base[key]
                || !reach.keyLayers.baseValues(key).contains(value)
                ? nil : value
        }
        guard
            var row = reading(
                further.map { reach.keyLayers.filing(key, at: $0) }
                    ?? reach.keyLayers,
                key,
                reach.unreadable,
                picked: isOwn ? nil : reachEdits.reach[.key]?[key],
                held: isOwn ? value : nil,
                Self.keyValueWords
            )
        else { return nil }
        if isOwn {
            // The shared one is gone: this row is the profile's alone.
            row.shared = false
            row.leftOut = []
            row.ownKey = true
        }
        let takers = keyTakers(
            key,
            value: isOwn ? value : further ?? filed,
            editing: editing
        )
        row.takenBy = takers.names
        row.clashing = takers.clashing
        let layer = RuleReachTable<String>.keyParts(key).layer
        if let layerRow = layerReach(layer) {
            row.lacking = Set(row.profiles).subtracting(layerRow.users)
            row.layerShared = layerRow.shared
        }
        return row
    }

    /// The checklist of a further key of the profile's own: no other
    /// profile's to tick while the action has another key here.
    private func extraKeyReading(
        _ reach: RuleReachSnapshot,
        editing: String
    ) -> RuleReachReading {
        let known = reach.keyLayers.profiles
        let order = profileMenuOrder.filter(known.contains)
        var row = RuleReachReading(
            editing: editing,
            loaded: reachLoaded,
            profiles: order + known.filter { !order.contains($0) },
            unreadable: reach.unreadable,
            shared: false,
            hasShared: false,
            users: [editing],
            own: [:],
            ownIsShared: [],
            leftOut: []
        )
        row.extraKey = true
        return row
    }

    /// Records what the trash of `binding`'s row takes with it. A
    /// further key of the profile's own is its alone, so it records
    /// nothing: a removal under its action would be the shared key's.
    func recordKeyRemoval(
        _ binding: KeyBinding,
        layer: String,
        _ removal: RuleRemoval
    ) {
        guard let key = RuleReachTable<String>.key(of: binding, layer: layer),
            !isFurtherKey(binding, key)
        else { return }
        if reachEdits.ownKeyRows[key] == binding.id {
            reachEdits.reach[.key]?[key] = nil
            return
        }
        guard !recordRowRemoval(binding, removal) else { return }
        recordRemoval(.key, key, removal)
    }

    /// The checklist a shortcut's trash asks with, nil where it only
    /// takes the row from this page: nobody shares it, or it is the
    /// profile's own key beside the shared one, or left by it.
    func keyRemovalReach(
        _ binding: KeyBinding,
        layer: String
    ) -> RuleReachReading? {
        guard offersReachColumn,
            let key = RuleReachTable<String>.key(of: binding, layer: layer),
            !isFurtherKey(binding, key),
            reachEdits.ownKeyRows[key] != binding.id,
            let row = keyReach(
                key,
                value: RuleReachTable<String>.value(of: binding)
            ), row.users.count > 1
        else { return nil }
        return row
    }

    private func isFurtherKey(_ binding: KeyBinding, _ key: String) -> Bool {
        guard let editing = reachProfile else { return false }
        return encodedReach?.keyLayers.extras[editing]?[key]?
            .contains(RuleReachTable<String>.value(of: binding)) ?? false
    }

    /// Ties the pick just made for `key` to the page's row at
    /// `value`, the profile's own.
    func noteOwnKeyRow(_ key: String, value: String) {
        let row = config.layers.lazy.flatMap { layer in
            layer.bindings.filter {
                RuleReachTable<String>.key(of: $0, layer: layer.name) == key
                    && RuleReachTable<String>.value(of: $0) == value
            }
        }.first
        reachEdits.ownKeyRows[key] = row?.id
    }

    /// Who binds this row's chord to another key, per profile, read
    /// off the encoded table — the one ticking would take the chord
    /// from — and where that is refused: a key sequence on either
    /// side, which a tick never takes nor loses (#3124 ▸ Ruling 1).
    private func keyTakers(
        _ key: String,
        value: String?,
        editing: String
    ) -> (names: [String: String], clashing: Set<String>) {
        guard let reach = encodedReach, let rivals = encodedKeyRivals
        else { return ([:], []) }
        let table = reach.keyLayers
        guard let value, !value.isEmpty
        else { return ([:], []) }
        let combo = RuleReachTable<String>.chord(of: key, value: value)
        var names: [String: String] = [:]
        var clashing: Set<String> = []
        for profile in table.profiles where profile != editing {
            guard let rival = rivals.rival(of: key, for: profile, combo: combo)
            else { continue }
            names[profile] = keyName(rival, templates: reach.keyTemplates)
            if RuleReachTable<String>.clashes(key, rival) {
                clashing.insert(profile)
            }
        }
        return (names, clashing)
    }
}
