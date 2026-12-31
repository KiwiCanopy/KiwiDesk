import Foundation

/// A page's gesture rows as the reach encode takes them.
extension RuleReachTable where Value == GestureAction {
    /// The rows of `maps` laid over the seeds, and this table's own for
    /// a layer that is none of `layers`: no row of the page's, so a
    /// layer deleted there leaves the shared base's rows standing
    /// (#3535).
    public func pageRows(
        _ maps: LayerGestures,
        layers: [String],
        shortcutBase: ShortcutBase,
        editing: String
    ) -> [String: GestureAction] {
        var rows = Self.gestureSeedsUnder(maps, shortcutBase: shortcutBase)
        let page = Set(layers).union([KeyLayer.defaultName])
        for (spelling, action) in resolved(for: editing) {
            guard let key = LayerGestureKey(spelling: spelling),
                !page.contains(key.layer)
            else { continue }
            rows[spelling] = action
        }
        return rows
    }

    /// The gesture picks the encode takes, as `KeyPageEdit` for keys:
    /// in a layer the base does not share, a new row starts on the
    /// layer's holders and a shared pick is theirs, so no row writes
    /// the layer's map into the shared base.
    public func scoped(
        _ picks: [String: RuleReach],
        page: [String: GestureAction],
        layers: RuleReachTable<Bool>,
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
            where isLoaded && resolved(spelling, for: editing) == nil:
                result[spelling] = .listed(holders)
            default:
                break
            }
        }
        return result
    }
}
