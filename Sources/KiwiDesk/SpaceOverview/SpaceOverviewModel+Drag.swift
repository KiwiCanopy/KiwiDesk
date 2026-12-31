import AppKit
import KiwiDeskCore

/// A window in the hand.
struct SpaceOverviewLift: Equatable {
    let window: WindowID
    let from: SpaceID
    /// Where in the window it was taken, as shares of its size.
    let grip: CGPoint
    /// Its size as it was taken, drawn a little smaller in the hand.
    let size: CGSize
    /// The pointer, global AX.
    var at: CGPoint
    /// The Space under the pointer it would go into, and why Core
    /// would refuse; asked as the pointer reaches the Space.
    var target: SpaceID?
    var refusal: OverviewMoveRefusal?

    static let shrink: CGFloat = 0.9
    /// The way a press goes before it is a drag.
    static let threshold: CGFloat = PressDrag.threshold

    var rect: CGRect {
        let size = CGSize(
            width: size.width * Self.shrink,
            height: size.height * Self.shrink
        )
        return CGRect(
            origin: CGPoint(
                x: at.x - grip.x * size.width,
                y: at.y - grip.y * size.height
            ),
            size: size
        )
    }
}

extension SpaceOverviewModel {
    /// Takes `id` at the global `point`, where the press began; false
    /// where it cannot be carried.
    @discardableResult
    func pickUp(_ id: WindowID, at point: CGPoint) -> Bool {
        guard !isOver, lift == nil, let (column, index) = place(of: id) else {
            return false
        }
        let space = column.spaces[index]
        guard space.window(id)?.info.block == nil,
            let drawn = space.drawn[id]
        else {
            onDeadKey()
            return false
        }
        let rect = column.geometry
            .rect(drawn, in: index, pan: space.pan.x)
            .offsetBy(dx: column.frame.minX, dy: column.frame.minY)
        lift = SpaceOverviewLift(
            window: id,
            from: space.id,
            grip: CGPoint(
                x: (point.x - rect.minX) / max(rect.width, 1),
                y: (point.y - rect.minY) / max(rect.height, 1)
            ),
            size: rect.size,
            at: point
        )
        hover = nil
        refusal = nil
        onChange()
        return true
    }

    func drag(to point: CGPoint) {
        guard lift != nil else { return }
        lift?.at = point
        retarget()
        onChange()
    }

    /// The Space under the pointer, its own one being none.
    private func retarget() {
        guard let lift else { return }
        let target = spaceUnder(lift.at).flatMap {
            $0 == lift.from ? nil : $0
        }
        guard target != lift.target else { return }
        self.lift?.target = target
        self.lift?.refusal = target.flatMap {
            doors.refusal(lift.window, $0)
        }
    }

    private func spaceUnder(_ point: CGPoint) -> SpaceID? {
        guard let column = column(at: point) else { return nil }
        let local = CGPoint(
            x: point.x - column.frame.minX,
            y: point.y - column.frame.minY
        )
        if let hit = column.hit(local) { return column.spaces[hit.space].id }
        // The gap around a Space counts as it, not the empty sides.
        let geometry = column.geometry
        return geometry.band(at: local.y).flatMap { index in
            let rect = geometry.rect(index).insetBy(dx: -20, dy: 0)
            return local.x >= rect.minX && local.x <= rect.maxX
                ? column.spaces[index].id : nil
        }
    }

    /// Lets the window go: into the Space under it, else back.
    func drop(cancel: Bool = false) {
        guard let lift else { return }
        self.lift = nil
        let target = cancel ? nil : lift.target
        // Asked again: what it would answer can have changed.
        let reason = target.flatMap { doors.refusal(lift.window, $0) }
        let moved =
            reason == nil
            && target.map { doors.move(lift.window, $0) } ?? false
        // A held window may have scrolled a stack between two Spaces.
        for column in columns { column.center(column.middle) }
        reload()
        fly(lift)
        if let target, moved {
            follow(lift.window, into: target)
        } else if target != nil {
            refuse(lift.window, reason)
        }
        onChange()
    }

    /// The window starts its way home from under the pointer.
    private func fly(_ lift: SpaceOverviewLift) {
        guard !still, let (column, index) = place(of: lift.window) else {
            return
        }
        let space = column.spaces[index]
        space.flying = lift.window
        space.drawn[lift.window] = column.geometry.desk(
            lift.rect.offsetBy(
                dx: -column.frame.minX,
                dy: -column.frame.minY
            ),
            in: index,
            pan: space.pan.x
        )
    }

    /// The ring stays with the window that moved; the view stays put.
    private func follow(_ id: WindowID, into space: SpaceID) {
        guard let (column, index) = place(of: id),
            column.spaces[index].id == space
        else { return }
        select(id, in: index, of: column, centring: false)
        column.center(Int(column.offset.x.rounded()))
    }

    private func refuse(_ id: WindowID, _ reason: OverviewMoveRefusal?) {
        let words =
            reason.map(DesktopsText.moveRefusal)
            ?? place(of: id)
            .flatMap { $0.column.spaces[$0.index].window(id)?.info }
            .map(DesktopsText.notMoved)
        refusal = words
        onDeadKey()
        if let words { onAnnounce(words) }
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
        retarget()
        return true
    }
}
