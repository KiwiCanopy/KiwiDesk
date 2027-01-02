import Foundation

/// The shared columns of a Scrolling row (#4619, `ColumnID`). A
/// label alone in the row stays: its mate may be away and comes
/// back to it.
extension Space {
    /// The members that carry `window`'s label, itself among them.
    func columnMates(of window: WindowID) -> [WindowID] {
        guard let label = sharedColumns[window] else { return [window] }
        return windows.filter { sharedColumns[$0] == label }
    }

    /// Takes `window` out of a column it shares with another member.
    mutating func leaveColumn(_ window: WindowID) {
        if columnMates(of: window).count > 1 {
            sharedColumns[window] = nil
        }
    }

    /// `index` moved off the inside of a shared column to its `side`,
    /// so a window put there splits none.
    func clearOfColumns(_ index: Int, _ side: NeighborSide) -> Int {
        ColumnID.slot(
            index,
            in: windows,
            column: nil,
            labels: sharedColumns,
            side: side
        )
    }

    /// Puts `window` back at `index` among the other members, in the
    /// shared `column` it left where that still has members: a drag
    /// taken back, an undo step replayed.
    mutating func putBack(
        _ window: WindowID,
        at index: Int,
        column: ColumnID?
    ) {
        windows.removeAll { $0 == window }
        let slot = ColumnID.slot(
            min(max(index, 0), windows.count),
            in: windows,
            column: column,
            labels: sharedColumns,
            side: .after
        )
        windows.insert(window, at: slot)
        sharedColumns[window] = column
        releaseScrollSlot()
        endMaximize()
    }

    /// Puts `window` into `target`'s column directly before or after
    /// it, a member or an arrival; whether anything changed. `fresh`
    /// labels a column that was `target`'s own. A no-op unless
    /// `target` is a member.
    @discardableResult
    public mutating func join(
        _ window: WindowID,
        _ side: NeighborSide,
        _ target: WindowID,
        fresh: ColumnID
    ) -> Bool {
        guard window != target, windows.contains(target) else {
            return false
        }
        let old = (windows, sharedColumns)
        let isMember = windows.contains(window)
        let label = sharedColumns[target] ?? fresh
        windows.removeAll { $0 == window }
        guard let index = windows.firstIndex(of: target) else {
            return false
        }
        windows.insert(window, at: side == .before ? index : index + 1)
        sharedColumns[target] = label
        sharedColumns[window] = label
        guard old != (windows, sharedColumns) else { return false }
        // An arrival keeps the slot, as `insert` does (#1353).
        if isMember {
            releaseScrollSlot()
            endMaximize()
        }
        return true
    }

    /// Moves a window towards the previous or next column: out of a
    /// shared one into its own on that side, alone in its column into
    /// the neighbor's end (owner, 2027-01-02). False past the row's
    /// end.
    public mutating func moveToColumn(
        _ window: WindowID,
        delta: Int,
        fresh: ColumnID,
        isTiled: (WindowID) -> Bool
    ) -> Bool {
        let columns = ColumnID.columns(
            of: windows.filter(isTiled),
            labels: sharedColumns
        )
        guard let at = columns.firstIndex(where: { $0.contains(window) })
        else { return false }
        if let mate = columns[at].first(where: { $0 != window }) {
            return place(
                window,
                delta > 0 ? .after : .before,
                mate,
                isTiled: isTiled
            )
        }
        guard columns.indices.contains(at + delta),
            let end = columns[at + delta].last
        else { return false }
        return join(window, .after, end, fresh: fresh)
    }

    /// Trades `window`'s whole column with the one beside it.
    public mutating func swapColumns(
        _ window: WindowID,
        delta: Int,
        isTiled: (WindowID) -> Bool
    ) -> Bool {
        let tiled = windows.filter(isTiled)
        var columns = ColumnID.columns(of: tiled, labels: sharedColumns)
        guard let at = columns.firstIndex(where: { $0.contains(window) }),
            columns.indices.contains(at + delta)
        else { return false }
        columns.swapAt(at, at + delta)
        rewrite(Array(columns.joined()), over: tiled)
        return true
    }

    /// Places an arrival in the focused column, or the last one where
    /// no tiled window has the focus; `position` counts inside it.
    public mutating func insertIntoFocusedColumn(
        _ window: WindowID,
        position: SpawnPlacement,
        fresh: ColumnID,
        isTiled: (WindowID) -> Bool
    ) {
        guard !windows.contains(window) else { return }
        let columns = ColumnID.columns(
            of: windows.filter(isTiled),
            labels: sharedColumns
        )
        let focus = focused.flatMap { isTiled($0) ? $0 : nil }
        let column =
            columns.first { column in
                focus.map(column.contains) ?? false
            } ?? columns.last
        guard let column, let first = column.first, let last = column.last
        else {
            windows.append(window)
            return
        }
        switch position {
        case .first: join(window, .before, first, fresh: fresh)
        case .last: join(window, .after, last, fresh: fresh)
        case .beforeFocused:
            join(window, .before, focus ?? last, fresh: fresh)
        case .afterFocused:
            join(window, .after, focus ?? last, fresh: fresh)
        }
    }

    /// Settles the label of windows a reorder moved as one block to
    /// where they stand in `order`, the tiled row: between two mates
    /// they join that column, beside their own they stay, and a whole
    /// column keeps its label anywhere else.
    mutating func settleColumn(
        of moved: [WindowID],
        in order: [WindowID]
    ) {
        guard !sharedColumns.isEmpty,
            let start = order.firstIndex(where: moved.contains),
            let end = order.lastIndex(where: moved.contains)
        else { return }
        func label(_ index: Int) -> ColumnID? {
            order.indices.contains(index)
                ? sharedColumns[order[index]] : nil
        }
        let before = label(start - 1)
        let after = label(end + 1)
        let enclosing = before == after ? before : nil
        for window in moved {
            guard let own = sharedColumns[window] else {
                sharedColumns[window] = enclosing
                continue
            }
            if let enclosing {
                sharedColumns[window] = enclosing
            } else if own != before, own != after,
                !columnMates(of: window).allSatisfy(moved.contains)
            {
                sharedColumns[window] = nil
            }
        }
    }

    /// Ends every shared column: each window has its own, in order.
    public mutating func endColumns() {
        sharedColumns = [:]
    }
}
