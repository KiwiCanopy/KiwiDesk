import Foundation

/// The rows a draft trashed that a layer's delete would take from the
/// edited profile first, as the files have them.
public struct TrashedRows: Equatable, Sendable {
    /// Shortcut rows, by the ids they have in the files.
    public var rows: Set<UUID>
    public var gestures: Set<LayerGestureKey>

    public init(
        rows: Set<UUID> = [],
        gestures: Set<LayerGestureKey> = []
    ) {
        self.rows = rows
        self.gestures = gestures
    }

    /// `left`, `layers` after a delete, with each trashed row in its
    /// place again. One in a layer that went goes with it.
    func restored(to left: [KeyLayer], from layers: [KeyLayer])
        -> [KeyLayer]
    {
        guard !rows.isEmpty else { return left }
        return left.map { layer in
            guard let was = layers.first(where: { $0.name == layer.name })
            else { return layer }
            let now = Dictionary(layer.bindings.map { ($0.id, $0) }) {
                first,
                _ in first
            }
            var layer = layer
            layer.bindings = was.bindings.compactMap {
                rows.contains($0.id) ? $0 : now[$0.id]
            }
            return layer
        }
    }
}

extension RuleReachSnapshot {
    /// The ids the files have for the rows `ids` of `opened`, the page of
    /// `profile` as it was opened.
    public func fileRows(
        _ ids: Set<UUID>,
        opened: [KeyLayer],
        of profile: String
    ) -> Set<UUID> {
        guard !ids.isEmpty else { return [] }
        let files =
            fileKeyOverrides[profile]?.resolved(onto: fileKeyBase)
            ?? fileKeyBase
        let pairs = KeyPageLink.pairs(KeyRowTable.rows(opened), files)
        return Set(ids.compactMap { pairs[$0] })
    }
}
