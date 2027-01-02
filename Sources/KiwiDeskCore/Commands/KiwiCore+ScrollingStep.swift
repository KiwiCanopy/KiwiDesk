import Foundation

/// The Scrolling row's array-order step (#147), split out of
/// `KiwiCore+NavigateCommand` for file size.
extension KiwiCore {
    /// Steps or reorders a Scrolling row in array order (#147).
    ///
    /// Along the scroll axis, `focus`/`swap` go to the next column:
    /// the row is the flat array, so array order IS spatial order,
    /// and slots pinned at a shared edge sliver (#142) cannot mislead
    /// a geometric search. In a shared column they take the shown
    /// window nearest by centre (#2619, #4619). Across the axis they
    /// step inside a shared column, its hidden windows included.
    /// Past an end both wrap when `wraps` (#168, #2493, #3755), a
    /// swap as `commitColumnSwap` says; else nil (→ geometric
    /// navigation), as for a floating focused window: no tiled
    /// window lies further that way, so only the float tier (#488)
    /// can answer.
    func scrollingStep(
        _ direction: Direction,
        space: Space,
        focused: WindowID,
        swapping: Bool,
        warp: Bool,
        wraps: Bool,
        skip: (WindowID) -> Bool
    ) -> CommandResponse? {
        let columns = scrollColumns(of: space)
        guard let at = columns.firstIndex(where: { $0.contains(focused) })
        else { return nil }
        let step: Int
        let target: WindowID?
        let along = rowStep(direction, in: space)
        if let along {
            step = along
            target = columnTarget(
                columns,
                from: at,
                step: step,
                focused: focused,
                space: space,
                swapping: swapping,
                wraps: wraps,
                skip: skip
            )
        } else {
            step = direction == .right || direction == .down ? 1 : -1
            let column = columns[at]
            target = column.firstIndex(of: focused).flatMap { index in
                Navigation.arrayStep(
                    from: index,
                    step: step,
                    count: column.count,
                    wrap: wraps && column.count > 1,
                    skip: { skip(column[$0]) }
                )
            }.map { column[$0] }
        }
        guard let target else { return nil }
        if swapping {
            if refuseSwapOntoTraveler(target, in: space) {
                return .ok()
            }
            commitColumnSwap(
                focused,
                target,
                step: step,
                column: at,
                of: columns,
                space: space
            )
        } else {
            // A scroll gesture passes false: a pointer moved
            // mid-gesture would carry it off its own screen.
            focusWindow(target, warp: warp)
        }
        return .ok()
    }

    /// The window a step along the row lands on, in the nearest column
    /// with one `skip` accepts.
    private func columnTarget(
        _ columns: [[WindowID]],
        from at: Int,
        step: Int,
        focused: WindowID,
        space: Space,
        swapping: Bool,
        wraps: Bool,
        skip: (WindowID) -> Bool
    ) -> WindowID? {
        let hidden = runHidden
        func open(_ column: Int) -> [WindowID] {
            columns[column].filter { !skip($0) && !hidden.contains($0) }
        }
        guard
            let next = Navigation.arrayStep(
                from: at,
                step: step,
                count: columns.count,
                // `count > 1` skips a pointless wrap-to-self.
                wrap: wraps && columns.count > 1,
                skip: { open($0).isEmpty }
            )
        else { return nil }
        let candidates = open(next)
        guard candidates.count > 1 else { return candidates.first }
        let slots = shownSlots()
        return slots[focused].flatMap { origin in
            Navigation.beside(
                origin,
                crossIsY: rowIsHorizontal(space),
                candidates: candidates.compactMap { id in
                    slots[id].map { (id, $0) }
                },
                tie: navigationTie(
                    from: focused,
                    tiled: Array(columns.joined()),
                    in: space,
                    swapping: swapping
                )
            )
        } ?? candidates.first
    }

    /// The swap's commit. Round an end, a step inside a column pushes
    /// the window there and its mates close up; a window alone in its
    /// column goes past the one it lands on, a column of its own
    /// (#3755). Every other swap trades places.
    private func commitColumnSwap(
        _ focused: WindowID,
        _ target: WindowID,
        step: Int,
        column at: Int,
        of columns: [[WindowID]],
        space: Space
    ) {
        let tiled = Array(columns.joined())
        let column = columns[at]
        guard let from = tiled.firstIndex(of: focused),
            let to = tiled.firstIndex(of: target),
            Self.isWrap(from: from, to: to, step: step)
        else { return commitSwap(focused, target, in: space) }
        if column.contains(target) {
            pushWrap(focused, to: target, in: column, space: space)
        } else if column.count == 1,
            let landing = columns.first(where: { $0.contains(target) }),
            let end = step > 0 ? landing.first : landing.last
        {
            pushWrap(focused, to: end, in: tiled, space: space)
        } else {
            commitSwap(focused, target, in: space)
        }
    }
}
