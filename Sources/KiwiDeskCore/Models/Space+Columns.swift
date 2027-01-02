import Foundation

/// The shared columns of a Scrolling row (#4619, `ColumnID`). A
/// label alone in the row stays: its mate may be away and comes
/// back to it.
extension Space {
    /// The members that carry `window`'s label, itself among them,
    /// wherever they stand; `ColumnID.columns` says what is drawn as
    /// one column.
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
        gatherColumns(around: windows.filter(isTiled))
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

    /// Settles the columns after a reorder moved a block to where it
    /// stands in `order`, the tiled row: between two mates it joins
    /// that column; a part no longer beside its mates leaves them; a
    /// whole column stays one anywhere.
    mutating func settleColumn(
        of moved: [WindowID],
        in order: [WindowID]
    ) {
        guard !sharedColumns.isEmpty,
            let start = order.firstIndex(where: moved.contains),
            let end = order.lastIndex(where: moved.contains)
        else { return }
        if start > 0, end + 1 < order.count,
            let label = sharedColumns[order[start - 1]],
            sharedColumns[order[end + 1]] == label
        {
            for window in moved { sharedColumns[window] = label }
        } else {
            var seats: [ColumnID: [WindowID]] = [:]
            let columns = ColumnID.columns(of: order, labels: sharedColumns)
            // A column's unmoved part is its seat, else its first one.
            for column in columns.filter({ !$0.allSatisfy(moved.contains) })
                + columns
            {
                guard let label = sharedColumns[column[0]] else { continue }
                if let seat = seats[label], seat != column {
                    for id in column { sharedColumns[id] = nil }
                } else {
                    seats[label] = column
                }
            }
        }
        gatherColumns(around: order)
    }

    /// Closes every shared column up at its last member in `row`, the
    /// tiled windows, else its last one, so no other window stands
    /// inside: a rewrite of the tiled slots leaves the others where
    /// they were, and a float inside would split the column once it
    /// tiles.
    mutating func gatherColumns(around row: [WindowID]) {
        guard !sharedColumns.isEmpty else { return }
        var members: [ColumnID: [WindowID]] = [:]
        var seats: [ColumnID: WindowID] = [:]
        for window in windows {
            guard let label = sharedColumns[window] else { continue }
            members[label, default: []].append(window)
            seats[label] = window
        }
        for window in row {
            if let label = sharedColumns[window] { seats[label] = window }
        }
        windows = windows.flatMap { window -> [WindowID] in
            guard let label = sharedColumns[window] else { return [window] }
            return seats[label] == window ? members[label] ?? [] : []
        }
    }

    /// Gives a member the label a record holds for it. It moves
    /// nothing: the record's row is replayed before its labels.
    mutating func label(_ window: WindowID, _ column: ColumnID) {
        sharedColumns[window] = column
    }

    /// Ends every shared column: each window has its own, in order.
    public mutating func endColumns() {
        sharedColumns = [:]
    }
}
