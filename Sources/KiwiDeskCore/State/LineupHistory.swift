import Foundation

/// The lineup trail (#3821 rulings 12, 13): the current lineup and
/// the lineups left, newest first. A lineup is left when it stops
/// being the current one, by a lineup verb or by one area changed
/// by hand, so `focus_lineup_last` restores what that change
/// broke. Pure and actor-free; `KiwiCore+LineupHistory` feeds it.
/// Session-only, like the Space trails it mirrors (ruling 22).
public struct LineupHistory: Sendable, Equatable {
    /// Entries kept; the oldest goes first.
    public static let capacity = 50

    /// The current lineup's name, nil where none is fully shown.
    public private(set) var current: String?
    /// The current lineup's cells, slot to Space, as last settled.
    public private(set) var currentCells: [String: String] = [:]
    /// The lineups left, newest first, never `current`.
    public private(set) var left: [String] = []
    /// The lineup a lineup verb showed last: among several fully
    /// shown, it is the current one (ruling 12).
    public private(set) var lastShown: String?

    public init() {}

    /// A lineup verb is about to show `name`.
    public mutating func willShow(_ name: String) {
        lastShown = name
    }

    /// `name` is the current lineup now, with `cells`; true where
    /// either changed (#4117). Only a new name moves the trail: the
    /// one it replaces, if any, becomes the newest left.
    @discardableResult
    public mutating func settle(
        current name: String?,
        cells: [String: String]
    ) -> Bool {
        guard name != current else {
            guard cells != currentCells else { return false }
            currentCells = cells
            return true
        }
        if let name { left.removeAll { $0 == name } }
        if let previous = current {
            left.removeAll { $0 == previous }
            left.insert(previous, at: 0)
            if left.count > Self.capacity {
                left.removeLast(left.count - Self.capacity)
            }
        }
        current = name
        currentCells = cells
        return true
    }

    /// A lineup's new name, wherever the trail holds the old one. The
    /// current one's cells clear, so the next settle announces it.
    mutating func rename(_ from: String, to: String) {
        if current == from {
            current = to
            currentCells = [:]
        }
        if lastShown == from { lastShown = to }
        left = left.map { $0 == from ? to : $0 }
    }

    /// Only lineups in `names` stay on the trail, so one deleted and
    /// defined again later starts with none.
    public mutating func keep(only names: Set<String>) {
        left.removeAll { !names.contains($0) }
        if let shown = lastShown, !names.contains(shown) {
            lastShown = nil
        }
    }

    /// The newest lineup left that `eligible` accepts.
    public func last(_ eligible: (String) -> Bool) -> String? {
        left.first(where: eligible)
    }

    /// Picks the current lineup among the fully shown ones, given in
    /// definition order: the one a verb showed last, else the first.
    public func pick(among fullyShown: [String]) -> String? {
        if let lastShown, fullyShown.contains(lastShown) {
            return lastShown
        }
        return fullyShown.first
    }
}
