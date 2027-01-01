import AppKit
import KiwiDeskCore

extension SpaceOverviewModel {
    /// Takes `id` at the global `point`, where the press began, and
    /// what goes with it; false where it cannot be carried.
    @discardableResult
    func pickUp(_ id: WindowID, at point: CGPoint) -> Bool {
        guard !isOver, lift == nil else { return false }
        let stood = placedRects()
        closeCarryRoom()
        let items = carry.dragged(id).compactMap {
            lifted($0, at: point, from: stood[$0]?.rect)
        }
        guard items.contains(where: { $0.id == id }) else {
            onDeadKey()
            return false
        }
        lift = SpaceOverviewLift(items: items, grabbed: id, at: point)
        lift?.gather.target = 1
        hover = nil
        clearLine()
        onChange()
        return true
    }

    private func lifted(
        _ id: WindowID,
        at point: CGPoint,
        from gap: CGRect?
    ) -> SpaceOverviewLift.Item? {
        guard let (column, index) = place(of: id) else { return nil }
        let space = column.spaces[index]
        guard let window = space.window(id), window.info.block == nil,
            let drawn = space.drawn[id]
        else { return nil }
        return .init(
            window: window,
            from: space.id,
            start: gap ?? global(drawn, in: index, of: column),
            startAt: point
        )
    }

    func drag(to point: CGPoint) {
        guard lift != nil else { return }
        lift?.at = point
        retarget()
        onChange()
    }

    /// Asks Core about what is under the pointer, once for each place.
    func retarget() {
        guard let lift else { return }
        let over = column(at: lift.at).flatMap { column in
            column.landing(
                at: local(lift.at, of: column),
                held: lift.ids,
                now: lift.over
            )
        }
        guard over != lift.over else { return }
        let before = lift.answer.landing
        let answer = over.map { self.answer($0, for: lift.ids) } ?? .init()
        self.lift?.over = over
        self.lift?.answer = answer
        if answer.landing != before { self.lift?.rested = 0 }
    }

    /// Where a drop on `over` really goes: an edge nothing can stand
    /// at and a swap that is refused fall back to the Space.
    func answer(
        _ over: SpaceOverviewLanding,
        for ids: [WindowID]
    ) -> SpaceOverviewLift.Answer {
        if case .swap(let target, _) = over, ids.count == 1,
            doors.swapRefusal(ids[0], target) == nil
        {
            return .init(landing: over)
        }
        let asked = ids.map { doors.landing($0, over.slot, over.space) }
        if asked.contains(.beside) { return .init(landing: over) }
        if asked.contains(.inSpace) {
            return .init(landing: .space(over.space))
        }
        for case .refused(let reason) in asked {
            return .init(refusal: reason)
        }
        return .init()
    }

    /// Lets the windows go: to the place shown, else back.
    func drop(cancel: Bool = false) {
        guard lift != nil else { return }
        if cancel || !isInRoom { closeRoom() }
        guard let lift else { return }
        let stood = placedRects()
        self.lift = nil
        let landing = cancel ? nil : lift.landing
        var from = lift.hand.merging(stood) { $1 }
        if case .swap(let target, _) = landing, let at = place(of: target) {
            from[target] = stoodRect(target, in: at.index, of: at.column)
        }
        let failures = landing.map { act(lift, $0) } ?? []
        // A drag of what was picked up ends the carry.
        if landing != nil, carry.contains(lift.grabbed) { carry.cancel() }
        // A held window may have scrolled a stack between two Spaces.
        for column in columns { column.center(column.middle) }
        for column in columns {
            for space in column.spaces { space.endPreview() }
        }
        reload(quiet: landing != nil)
        fly(from)
        let stayed = Set(failures.map(\.window))
        let moved = lift.ids.filter { !stayed.contains($0) }
        if let landing, let first = moved.first {
            follow(
                moved.contains(lift.grabbed) ? lift.grabbed : first,
                into: landing.space
            )
        }
        if let failure = failures.first {
            refuse(failure.window, failure.reason)
        } else if !cancel, landing == nil, let reason = lift.answer.refusal {
            refuse(lift.grabbed, reason)
        }
        onChange()
    }

    private func act(
        _ lift: SpaceOverviewLift,
        _ landing: SpaceOverviewLanding
    ) -> [KiwiCore.OverviewDropFailure] {
        guard case .swap(let target, _) = landing else {
            return doors.drop(lift.ids, landing.slot, landing.space)
        }
        return doors.swap(lift.grabbed, target)
            ? [] : [.init(window: lift.grabbed, reason: nil)]
    }

    /// The windows go on from where they were drawn to the places the
    /// last reading gave them, over other Spaces uncut.
    func fly(_ from: [WindowID: StoodRect]) {
        for (id, stood) in from {
            guard let (column, index) = place(of: id) else { continue }
            put(id, stood, in: index, of: column)
            let space = column.spaces[index]
            // From another Space's height it would be cut away.
            if !still, let at = space.drawn[id],
                !(0...space.bounds.height).contains(at.midY)
            {
                space.flying.insert(id)
            }
        }
    }

    /// The ring stays with the window that moved; the view stays put.
    func follow(_ id: WindowID, into space: SpaceID) {
        guard let (column, index) = place(of: id),
            column.spaces[index].id == space
        else { return }
        let before = selection
        select(id, in: index, of: column, centring: false)
        // The reading may have selected it already, unspoken.
        if selection == before, let words = SpaceOverviewText.spoken(self) {
            onAnnounce(words)
        }
        column.center(Int(column.offset.x.rounded()))
    }

    func refuse(_ id: WindowID, _ reason: OverviewMoveRefusal?) {
        let words =
            reason.map(DesktopsText.moveRefusal)
            ?? place(of: id)
            .flatMap { $0.column.spaces[$0.index].window(id)?.info }
            .map(DesktopsText.notMoved)
        refusal = words
        onDeadKey()
        if let words { onAnnounce(words) }
        onChange()
    }

    /// The stack runs on while the hand holds a window at a screen's
    /// top or bottom; whether it does.
    func stepDragScroll(_ dt: Double) -> Bool {
        guard let lift, let column = column(at: lift.at),
            !fingers.isTouching(column.display)
        else { return false }
        let edge = 0.09 * column.frame.height
        let top = lift.at.y - column.frame.minY
        let bottom = column.frame.maxY - lift.at.y
        let push =
            top < edge
            ? -(1 - top / edge)
            : bottom < edge ? 1 - bottom / edge : 0
        let last = Double(max(column.spaces.count - 1, 0))
        let x = min(max(column.offset.x + push * 1.8 * dt, 0), last)
        guard push != 0, x != column.offset.x else { return false }
        column.offset.jump(to: x)
        return true
    }
}
