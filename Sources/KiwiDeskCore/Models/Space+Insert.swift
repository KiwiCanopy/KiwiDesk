import Foundation

/// Where an arrival enters the order.
extension Space {
    /// Appends window if not already present.
    public mutating func append(_ window: WindowID) {
        guard !windows.contains(window) else { return }
        windows.append(window)
    }

    /// Inserts window after anchor, past the anchor's shared column
    /// (#4619), or appends if anchor missing.
    public mutating func insert(
        _ window: WindowID,
        after anchor: WindowID?
    ) {
        guard !windows.contains(window) else { return }
        if let anchor,
            let index = windows.firstIndex(of: anchor)
        {
            windows.insert(window, at: clearOfColumns(index + 1, .after))
        } else {
            windows.append(window)
        }
    }

    /// Inserts window before the first member ranked above it,
    /// else last — so members returning in any order rebuild the
    /// order their ranks describe (#1207). A member with no rank
    /// (a spawn, a carried sticky) is passed over. `column` is the
    /// shared one it left (#4619): it goes back among its mates, by
    /// rank; any other window goes behind a column its rank falls
    /// inside.
    public mutating func insert(
        _ window: WindowID,
        rank: Int,
        ranks: [WindowID: Int],
        column: ColumnID? = nil
    ) {
        guard !windows.contains(window) else { return }
        let index = Self.rankedSlot(
            rank: rank,
            in: windows,
            ranks: ranks,
            column: column,
            labels: sharedColumns
        )
        windows.insert(window, at: index)
        sharedColumns[window] = column
    }

    /// Where a member of `rank` goes in `members`: before the
    /// first one ranked above it, else last.
    private static func rankedInsertionIndex(
        rank: Int,
        in members: [WindowID],
        ranks: [WindowID: Int]
    ) -> Int {
        members.firstIndex { member in
            ranks[member].map { $0 > rank } ?? false
        } ?? members.count
    }

    /// `rankedInsertionIndex` past the shared columns (#4619): among
    /// the mates `column` still has in `members`, else off the inside
    /// of any other column. The one copy the fold, the held row and
    /// the away-member merge (#1146) share.
    static func rankedSlot(
        rank: Int,
        in members: [WindowID],
        ranks: [WindowID: Int],
        column: ColumnID?,
        labels: [WindowID: ColumnID]
    ) -> Int {
        ColumnID.slot(
            rankedInsertionIndex(rank: rank, in: members, ranks: ranks),
            in: members,
            column: column,
            labels: labels,
            side: .after
        )
    }

    /// Inserts window per layout spawn placement rule.
    public mutating func insert(
        _ window: WindowID,
        placement: SpawnPlacement
    ) {
        guard !windows.contains(window) else { return }
        switch placement {
        case .first:
            windows.insert(window, at: 0)
        case .last:
            windows.append(window)
        case .beforeFocused:
            if let focused,
                let index = windows.firstIndex(of: focused)
            {
                windows.insert(window, at: clearOfColumns(index, .before))
            } else {
                windows.append(window)
            }
        case .afterFocused:
            insert(window, after: focused)
        }
    }
}
