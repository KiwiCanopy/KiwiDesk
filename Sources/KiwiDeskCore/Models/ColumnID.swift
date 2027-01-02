import Foundation

/// The label the windows of one shared Scrolling column carry
/// (#4619). A column is a run of neighboring tiled windows with one
/// label; a window without one has a column of its own. Made by the
/// caller of the write that first shares a column, so `Space` stays
/// deterministic.
public struct ColumnID: Hashable, Sendable, Codable {
    public let raw: UUID

    public init(_ raw: UUID = UUID()) {
        self.raw = raw
    }

    public init(from decoder: Decoder) throws {
        raw = try decoder.singleValueContainer().decode(UUID.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(raw)
    }

    /// The columns `labels` cuts `tiled` into, in row order.
    public static func columns(
        of tiled: [WindowID],
        labels: [WindowID: ColumnID]
    ) -> [[WindowID]] {
        var columns: [[WindowID]] = []
        for id in tiled {
            if let label = labels[id], let last = columns.last?.last,
                labels[last] == label
            {
                columns[columns.count - 1].append(id)
            } else {
                columns.append([id])
            }
        }
        return columns
    }

    /// The slot nearest `index` that keeps every column whole: inside
    /// `column`'s span where it has members, else off the inside of
    /// any other, on its `side`.
    static func slot(
        _ index: Int,
        in members: [WindowID],
        column: ColumnID?,
        labels: [WindowID: ColumnID],
        side: NeighborSide
    ) -> Int {
        guard !labels.isEmpty else { return index }
        func span(_ label: ColumnID) -> (first: Int, end: Int)? {
            guard
                let first = members.firstIndex(where: {
                    labels[$0] == label
                }),
                let last = members.lastIndex(where: {
                    labels[$0] == label
                })
            else { return nil }
            return (first, last + 1)
        }
        if let column, let own = span(column) {
            return min(max(index, own.first), own.end)
        }
        var index = index
        // Two Desktops' columns can interleave mid-switch, so one
        // column's edge can lie inside another.
        for _ in members {
            let split = members.lazy.compactMap { labels[$0] }
                .compactMap(span)
                .first { $0.first < index && index < $0.end }
            guard let split else { break }
            index = side == .after ? split.end : split.first
        }
        return index
    }
}
