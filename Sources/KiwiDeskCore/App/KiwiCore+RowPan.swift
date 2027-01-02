import AppKit

/// A two-finger swipe moves a Scrolling row with the fingers (#4515,
/// ruled 2026-12-31, docs/design-decisions.md). The lift lands on the
/// nearest window; a wheel, the keyboard and a row with nowhere to
/// go keep the steps. Focus moves at the lift alone, save at an edge
/// the row may not cross, where the arriving window comes to the
/// front early and takes the keys with it while state focus stays.
extension KiwiCore {
    /// Whether `event` belongs to a touch that moves the row; false
    /// leaves it to the steps.
    func handleRowPan(
        _ event: ScrollGestureEvent,
        session: ScrollPanSession
    ) -> Bool {
        if event.kind == .began {
            session.travel = ScrollFingerTravel()
            session.movesRow =
                event.input == .trackpad
                && session.space.flatMap(measureRowPan) != nil
        }
        guard session.movesRow else { return false }
        endRowPanIfFocusMoved()
        switch event.kind {
        case .began: break
        case .changed:
            guard !event.momentum,
                let run = session.travel.feed(event.delta, at: event.time)
            else { break }
            // A pan that ended mid-touch does not start again.
            if tiler.rowPan == nil, !session.begunRow {
                session.begunRow = true
                session.space.map(beginRowPan)
            }
            moveRowPan(by: run)
        case .lifted:
            landRowPan(speed: session.travel.speed(at: event.time))
        case .ended:
            // A lift before it left nothing to end.
            interruptRowPan()
            session.space = nil
            session.movesRow = false
            session.begunRow = false
        }
        return true
    }

    /// Ends the pan with no landing: the start window keeps the focus
    /// and the row goes back to it.
    func interruptRowPan() {
        guard tiler.rowPan != nil else { return }
        let owesRestack = dropRowPan()
        retileWithScrollDuration()
        if owesRestack { scheduleZOrderRestore() }
    }

    /// A focus moved by a caller whose own retile is not coming.
    private func endRowPanIfFocusMoved() {
        guard let pan = tiler.rowPan,
            state.workspaces.activeSpace != pan.space
                || activeSpace.flatMap({ state.focusAnchor(of: $0) })
                    != pan.startFocus
        else { return }
        interruptRowPan()
    }

    /// Ends the pan where the row is no longer the one it measured, a
    /// window fills over it, or the focus moved: every such change
    /// retiles, so `retile` asks, and its own pass, or the one a held
    /// motion gate owes, then places the windows. True where the caller
    /// owes a z-order restore, scheduled once that pass is out (#153).
    func endRowPanIfRowChanged() -> Bool {
        guard let pan = tiler.rowPan else { return false }
        if pan.space == state.workspaces.activeSpace,
            let input = tiler.layoutInput(state: state),
            input.space.mode == .scrolling,
            state.maximizedWindow(of: input.space) == nil,
            state.focusAnchor(of: input.space) == pan.startFocus,
            pan.matches(input.tiled, in: input.context)
        {
            return false
        }
        return dropRowPan()
    }

    /// Whether a focus report is the pan's own edge raise answering:
    /// state focus stays put for as long as the fingers hold the row,
    /// longer than an echo stamp lives. A click is never one.
    func isRowPanRaise(_ id: WindowID, now: Date) -> Bool {
        tiler.rowPan?.raised.contains(id) == true
            && !recentClickReached(id, now: now)
    }

    private func measureRowPan(_ id: SpaceID) -> RowPan? {
        guard id == state.workspaces.activeSpace,
            let input = tiler.layoutInput(state: state),
            input.space.mode == .scrolling,
            // A filled window has no place in the row to move to.
            state.maximizedWindow(of: input.space) == nil,
            let row = ScrollPan(input.tiled, in: input.context)
        else { return nil }
        return RowPan(
            space: id,
            row: row,
            startFocus: state.focusAnchor(of: input.space)
        )
    }

    private func beginRowPan(on id: SpaceID) {
        guard let pan = measureRowPan(id),
            let screen = TilingEngine.screen(for: id, in: state)
        else { return }
        // A slide it catches goes on from where it is drawn.
        var drawn: [WindowID: CGRect] = [:]
        for window in pan.row.moving {
            drawn[window] = tiler.animation.drawnFrame(window: window)
        }
        if let offset = pan.row.offset(drawn: drawn) {
            pan.row.start(at: offset)
        }
        var reported: [WindowID: CGRect] = [:]
        for window in pan.row.moving {
            reported[window] = state.windows[window]?.frame
        }
        _ = tiler.beginRowPan(pan, reported: reported, on: screen)
    }

    private func moveRowPan(by run: CGFloat) {
        guard let pan = tiler.rowPan else { return }
        pan.row.move(by: run)
        tiler.moveRowPan(pan)
        guard
            let arriving = pan.row.arrival(
                skipping: lensKeySkip() ?? { _ in false }
            ),
            !raiseCrossesDesktops(arriving)
        else { return }
        // A shared column comes to the front whole.
        let column = pan.row.row?.shown(of: arriving) ?? [arriving]
        for id in column where id != arriving {
            pan.raised.append(id)
            raiseWindow(id)
        }
        pan.raised.append(arriving)
        raiseWindow(arriving)
    }

    private func landRowPan(speed: CGFloat) {
        guard let pan = tiler.rowPan else { return }
        let row = pan.row
        let landing = row.landing(
            speed: speed,
            skipping: lensKeySkip() ?? { _ in false }
        )
        let spring = Spring.window(
            durationMS: tiler.animation.scrollDurationMS
        )
        // Each edge raise left its window on top of the edge pile.
        defer { if !pan.raised.isEmpty { scheduleZOrderRestore() } }
        tiler.endRowPan(
            speeds: row.launch(
                speed: speed,
                to: row.rest(landingOn: landing.index),
                rate: spring.stiffness.squareRoot()
            )
        )
        if landing.index != row.startIndex,
            focusWindow(
                landedWindow(row, at: landing.index),
                warp: false,
                panned: true
            )
        {
            return
        }
        giveBackRowPanFocus(pan)
        retileWithScrollDuration()
        guard let way = landing.offEnd else { return }
        // Off the row's end the arrow keys answer: a float beyond it
        // (#488), the wrap, which slow travel never takes, or the bump.
        _ = navigate(
            [
                .string(
                    Self.direction(way, horizontal: row.horizontal)
                        .rawValue
                )
            ],
            swapping: false,
            warp: false,
            wrap: landing.flicked ? focusWrap.mode.withinScreen : .off
        )
    }

    /// The window the lift focuses, a shared column's by the rule a
    /// step onto it takes (#4619).
    private func landedWindow(_ row: ScrollPan, at index: Int) -> WindowID {
        row.window(
            landingOn: index,
            tie: activeSpace.map {
                navigationTie(
                    from: row.tiled[row.startIndex],
                    tiled: row.windows,
                    in: $0,
                    swapping: false
                )
            } ?? .none,
            skipping: lensKeySkip() ?? { _ in false }
        )
    }

    /// True where an edge raise left the edge pile out of order.
    private func dropRowPan() -> Bool {
        guard let pan = tiler.rowPan else { return false }
        tiler.endRowPan()
        giveBackRowPanFocus(pan)
        // The restore reads the active Space alone.
        return !pan.raised.isEmpty
            && state.workspaces.activeSpace == pan.space
    }

    /// Brings the start window back in front of one an edge raised,
    /// and the floats over both: state focus never left it, so no
    /// focus change owes them. Nothing where the focus moved since.
    private func giveBackRowPanFocus(_ pan: RowPan) {
        guard let raised = pan.raised.last, let start = pan.startFocus,
            let space = activeSpace, space.id == pan.space,
            state.focusAnchor(of: space) == start,
            !raiseCrossesDesktops(start)
        else { return }
        raiseWindow(start)
        raiseFloatsAbove(afterFocusing: start, leaving: raised)
    }
}
