import KiwiDeskCore

/// The gesture rows' picks of a renamed or deleted layer (#3535),
/// keyed by `LayerGestureKey` spelling as the gesture reach table
/// keys a row: the `LayerRowPicks` of the gesture family.
enum LayerGesturePicks {
    /// The gesture `spelling` under the layer's new name.
    static func moved(
        _ spelling: String,
        from old: String,
        to new: String
    ) -> String {
        guard let key = LayerGestureKey(spelling: spelling), key.layer == old
        else { return spelling }
        return LayerGestureKey(new, key.key).spelling
    }

    /// The picks of `old`'s gesture rows follow the new name.
    static func renamed(
        _ edits: inout RuleReachEdits,
        from old: String,
        to new: String
    ) {
        func moved(_ spelling: String) -> String {
            Self.moved(spelling, from: old, to: new)
        }
        func rekey<V>(_ map: [String: V]?) -> [String: V]? {
            map.map { map in
                Dictionary(map.map { (moved($0.key), $0.value) }) { $1 }
            }
        }
        func moved(_ row: ReachSubject) -> ReachSubject {
            guard row.family == .gesture else { return row }
            return ReachSubject(family: .gesture, key: moved(row.key))
        }
        edits.reach[.gesture] = rekey(edits.reach[.gesture])
        edits.removal[.gesture] = rekey(edits.removal[.gesture])
        edits.origins = Dictionary(
            edits.origins.map { (moved($0.key), $0.value.map(moved)) }
        ) { $1 }
    }

    /// A deleted layer takes its gesture rows' picks.
    static func deleted(_ edits: inout RuleReachEdits, layer: String) {
        func gone(_ spelling: String) -> Bool {
            LayerGestureKey(spelling: spelling)?.layer == layer
        }
        edits.reach[.gesture] =
            edits.reach[.gesture]?.filter { !gone($0.key) }
        edits.removal[.gesture] =
            edits.removal[.gesture]?.filter { !gone($0.key) }
        edits.origins = edits.origins.filter {
            $0.key.family != .gesture || !gone($0.key.key)
        }
    }

    /// A gesture pick on a layer other than `default` names only
    /// the layer's holders, as `LayerRowPicks.keep` does for keys: a
    /// tick left on a profile the layer leaves would write its map
    /// back there.
    static func keep(
        _ edits: inout RuleReachEdits,
        layer: String,
        holders: Set<String>,
        shared: Bool
    ) {
        guard layer != KeyLayer.defaultName,
            var picks = edits.reach[.gesture]
        else { return }
        for (spelling, pick) in picks
        where LayerGestureKey(spelling: spelling)?.layer == layer {
            switch pick.reach {
            case .listed(let members):
                picks[spelling]?.reach = .listed(
                    members.intersection(holders)
                )
            case .shared(let joining):
                picks[spelling]?.reach =
                    shared
                    ? .shared(joining: joining.intersection(holders))
                    : .listed(holders)
            }
        }
        edits.reach[.gesture] = picks
    }

    /// The gesture picks the encode takes, as Core's `KeyPageEdit`
    /// for keys: in a layer the base does not share, a new row
    /// starts on the layer's holders and a shared pick is theirs, so
    /// no row writes the layer's map into the shared base.
    static func scoped(
        _ picks: [String: RuleReach],
        page: [String: GestureAction],
        layers: RuleReachTable<Bool>,
        gestures: RuleReachTable<GestureAction>,
        editing: String,
        isLoaded: Bool
    ) -> [String: RuleReach] {
        var result = picks
        for spelling in Set(page.keys).union(picks.keys) {
            guard let layer = LayerGestureKey(spelling: spelling)?.layer,
                layer != KeyLayer.defaultName,
                layers.base[layer] == nil
            else { continue }
            let holders = Set(
                layers.profiles.filter {
                    layers.resolved(layer, for: $0) != nil
                }
            ).union([editing])
            switch picks[spelling] {
            case .shared?:
                result[spelling] = .listed(holders)
            case nil
            where isLoaded
                && gestures.resolved(spelling, for: editing) == nil:
                result[spelling] = .listed(holders)
            default:
                break
            }
        }
        return result
    }
}
