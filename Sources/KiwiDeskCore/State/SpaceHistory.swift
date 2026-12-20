import Foundation

/// The Spaces visited, as a browser keeps pages (#1655): one trail
/// per area — a screen's one area where it is not split (#3517) —
/// and one across every screen, both recorded always so
/// switching `space_history` loses nothing. A visit pushes and
/// clears the forward half; Back and Forward move a cursor and
/// never push. Pure and actor-free; `KiwiCore+SpaceHistory` owns
/// the one instance and feeds it. Session-only by ruling: an
/// in-place restart starts it fresh (`SnapshotStoreCensusTests`).
public struct SpaceHistory: Sendable, Equatable {
    /// Which trail: an area's own, or the one across all screens.
    public enum Key: Hashable, Sendable {
        case area(PlacementID)
        case allScreens
    }

    /// One trail and where along it the user stands.
    struct Trail: Sendable, Equatable {
        var visits: [SpaceID] = []
        var cursor = 0
        /// The Space the cursor stood on before its last `visit`
        /// or `move`: what `focus_space_last` returns to (#3206).
        var left: SpaceID?

        /// The trail with each entry as `map` answers, nil dropping
        /// it. A repeat that makes adjacent collapses, the cursor
        /// staying on the entry it stood on, or the one before.
        func remapped(_ map: (SpaceID) -> SpaceID?) -> Trail {
            var kept = Trail()
            kept.left = left.flatMap(map)
            for (index, visit) in visits.enumerated() {
                guard let entry = map(visit) else { continue }
                if kept.visits.last != entry { kept.visits.append(entry) }
                if index <= cursor { kept.cursor = kept.visits.count - 1 }
            }
            return kept
        }
    }

    /// Entries kept per trail; the oldest goes first.
    public static let capacity = 50

    private(set) var trails: [Key: Trail] = [:]

    public init() {}

    /// `space` is now shown under `key`. The Space the cursor
    /// stands on is no visit — a Back or Forward landing, or a
    /// re-report of the same state.
    public mutating func visit(_ space: SpaceID, under key: Key) {
        var trail = trails[key] ?? Trail()
        if trail.visits.indices.contains(trail.cursor),
            trail.visits[trail.cursor] == space
        {
            return
        }
        if !trail.visits.isEmpty {
            trail.left = trail.visits[trail.cursor]
            trail.visits.removeSubrange((trail.cursor + 1)...)
        }
        trail.visits.append(space)
        if trail.visits.count > Self.capacity {
            trail.visits.removeFirst(
                trail.visits.count - Self.capacity
            )
        }
        trail.cursor = trail.visits.count - 1
        trails[key] = trail
    }

    /// The nearest entry `by` steps along (−1 back, +1 forward)
    /// that `reachable` accepts and that is not `shown`, with its
    /// index; nil at the end of the trail.
    public func step(
        under key: Key,
        by direction: Int,
        shown: SpaceID?,
        reachable: (SpaceID) -> Bool
    ) -> (index: Int, space: SpaceID)? {
        guard let trail = trails[key], direction != 0 else { return nil }
        var index = trail.cursor + direction.signum()
        while trail.visits.indices.contains(index) {
            let space = trail.visits[index]
            if space != shown, reachable(space) {
                return (index, space)
            }
            index += direction.signum()
        }
        return nil
    }

    /// The Space to toggle back to (#3206): the one the cursor
    /// left, else the nearest reachable entry back; nil where
    /// neither is reachable or both are `shown`.
    public func last(
        under key: Key,
        shown: SpaceID?,
        reachable: (SpaceID) -> Bool
    ) -> SpaceID? {
        if let left = trails[key]?.left, left != shown, reachable(left) {
            return left
        }
        return step(
            under: key,
            by: -1,
            shown: shown,
            reachable: reachable
        )?.space
    }

    /// Stands the cursor on `index`, which `step` returned.
    public mutating func move(under key: Key, to index: Int) {
        guard var trail = trails[key],
            trail.visits.indices.contains(index)
        else { return }
        if index != trail.cursor {
            trail.left = trail.visits[trail.cursor]
        }
        trail.cursor = index
        trails[key] = trail
    }

    /// A held Space renumbered or gone home: its visits follow it.
    public mutating func rekey(_ old: SpaceID, to new: SpaceID) {
        trails = trails.mapValues { trail in
            trail.remapped { $0 == old ? new : $0 }
        }
    }

    /// A Space dropped: its visits go, the cursor staying on the
    /// entry it stood on, or the nearest one before it.
    public mutating func forget(_ space: SpaceID) {
        trails =
            trails
            .mapValues { $0.remapped { $0 == space ? nil : $0 } }
            .filter { !$0.value.visits.isEmpty }
    }

    /// Drops the trails of areas no screen lays out any more — a
    /// screen unplugged, an area merged away.
    public mutating func keepAreas(_ areas: Set<PlacementID>) {
        trails = trails.filter { key, _ in
            guard case .area(let id) = key else { return true }
            return areas.contains(id)
        }
    }

    /// A trail's entries and cursor, for tests and diagnostics.
    public func entries(under key: Key) -> (list: [SpaceID], cursor: Int) {
        let trail = trails[key] ?? Trail()
        return (trail.visits, trail.cursor)
    }
}
