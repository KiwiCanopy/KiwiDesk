import Foundation

/// Which of KiwiHub's sides are on and the order ⇥ steps them
/// (`kiwihub.side`, `kiwihub.side_order`, #4166): app-wide, and
/// empty by default. Names stay strings, so a file that names a
/// side of a later release still decodes: an unknown name is
/// skipped and kept. Renaming a side owes a `ConfigMigration` step
/// for both keys. The Clipboard side's on/off is this Mac's own
/// (#4167) and never joins `enabled`; only its place does.
public struct KiwiHubSides: Equatable, Sendable {
    private(set) var order: [String] = []
    /// Only what differs from a side's default.
    private(set) var enabled: [String: Bool] = [:]

    public init() {}

    init(order: [String], enabled: [String: Bool]) {
        self.order = order
        self.enabled = enabled
    }

    /// Every side in the order kept: the first of a repeated name
    /// counts, and a side the order leaves out follows the rest.
    public var ordered: [KiwiHubSide] {
        let named = order.compactMap(KiwiHubSide.init(named:))
        return (named + KiwiHubSide.allCases).reduce(into: []) {
            if !$0.contains($1) { $0.append($1) }
        }
    }

    /// The sides whose on/off is stored here: all but Clipboard.
    private var stored: [KiwiHubSide] {
        ordered.filter { $0 != .clipboard }
    }

    /// Those that are on, in order, never empty: a file that turns
    /// every known side off shows the first one.
    public var shown: [KiwiHubSide] {
        let on = stored.filter { enabled[$0.rawValue] ?? true }
        return on.isEmpty ? Array(stored.prefix(1)) : on
    }

    /// `shown` with the Clipboard side where it is on: after the
    /// sides the order names ahead of it, else last. It never counts
    /// as the last side, so another one always shows.
    func shown(clipboardOn: Bool) -> [KiwiHubSide] {
        guard clipboardOn else { return shown }
        var sides = shown
        let ahead = order.firstIndex(of: KiwiHubSide.clipboard.rawValue)
            .map { Set(order[..<$0]) }
        let place =
            ahead.map { ahead in
                sides.lastIndex { ahead.contains($0.rawValue) }
                    .map { $0 + 1 } ?? 0
            } ?? sides.endIndex
        sides.insert(.clipboard, at: place)
        return sides
    }

    /// Whether `side` is the one that has to stay.
    public func isLast(_ side: KiwiHubSide) -> Bool { shown == [side] }

    /// Turns `side` on or off; false where it is the last one, or
    /// Clipboard, which the history's own switch turns on.
    public mutating func set(_ side: KiwiHubSide, on: Bool) -> Bool {
        guard side != .clipboard, on || !isLast(side) else { return false }
        // The side shown for want of any other is on from here.
        for shown in shown { enabled[shown.rawValue] = nil }
        enabled[side.rawValue] = on ? nil : false
        return true
    }

    /// Puts `sides` first, in this order; the rest follow in the
    /// default order, and names no release here knows stay, last.
    public mutating func reorder(_ sides: [KiwiHubSide]) {
        let unknown = order.filter { KiwiHubSide(named: $0) == nil }
        order = sides.map(\.rawValue)
        let isDefault = ordered == KiwiHubSide.allCases
        order = isDefault ? [] : ordered.map(\.rawValue)
        order += unknown
    }
}
