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
        let further = reach.keyLayers.extras[editing]?[key] ?? []
        let filed = reach.keyLayers.resolved(key, for: editing)
        let isOwn = value.map(further.contains) ?? false
        if isOwn, filed != nil || further.count > 1 {
            return extraKeyReading(reach, editing: editing)
        }
        guard
            var row = reading(
                reach.keyLayers,
                key,
                reach.unreadable,
                picked: reachEdits.reach[.key]?[key],
                Self.keyValueWords
            )
        else { return nil }
        if isOwn {
            // The shared one is gone: this row is the profile's alone.
            row.shared = false
            row.users = [editing]
            row.leftOut = []
        }
        let takers = keyTakers(
            key,
            value: isOwn ? value : filed,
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

    /// A further key's checklist: this profile's, and no other's to
    /// tick while the action has another key here.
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
    /// further key is this profile's alone, so it records nothing: a
    /// removal under its action would be the shared key's.
    func recordKeyRemoval(
        _ binding: KeyBinding,
        layer: String,
        _ removal: RuleRemoval
    ) {
        guard let key = RuleReachTable<String>.key(of: binding, layer: layer)
        else { return }
        let value = RuleReachTable<String>.value(of: binding)
        let further =
            reachProfile.flatMap {
                encodedReach?.keyLayers.extras[$0]?[key]
            } ?? []
        if further.contains(value) { return }
        if encodedReach?.promotedKeys.contains(key) == true {
            reachEdits.reach[.key]?[key] = nil
            return
        }
        // A pick made for this row is not the further one's.
        if !further.isEmpty { reachEdits.reach[.key]?[key] = nil }
        recordRemoval(.key, key, removal)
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
