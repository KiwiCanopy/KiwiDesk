import CoreGraphics
import KiwiDeskCore

/// Fingers and wheels: up and down through the Spaces, sideways
/// along the one under the pointer.
extension SpaceOverviewModel {
    /// `dx` and `dy` in points as macOS reports them, `time` in
    /// seconds.
    func scroll(
        dx: CGFloat,
        dy: CGFloat,
        at point: CGPoint,
        _ phase: SpaceOverviewFingers.Phase,
        time: Double
    ) {
        guard !isOver, let column = scrolled(phase, at: point) else {
            return
        }
        switch phase {
        case .wheel:
            wheel(dx: dx, dy: dy, at: point, in: column, time: time)
        case .began:
            refusal = nil
            fingers.begin(on: column.display)
            // Resting fingers catch what is still moving.
            column.offset.jump(to: column.offset.x)
            hover = nil
            move(dx, dy, at: point, in: column, time: time)
        case .changed:
            move(dx, dy, at: point, in: column, time: time)
        case .ended:
            letGo(column, time: time)
        }
        onChange()
    }

    /// A gesture stays with the screen it began on.
    private func scrolled(
        _ phase: SpaceOverviewFingers.Phase,
        at point: CGPoint
    ) -> SpaceOverviewColumn? {
        switch phase {
        case .wheel, .began: column(at: point)
        case .changed, .ended: fingers.display.flatMap(column(of:))
        }
    }

    private func move(
        _ dx: CGFloat,
        _ dy: CGFloat,
        at point: CGPoint,
        in column: SpaceOverviewColumn,
        time: Double
    ) {
        let geometry = column.geometry
        let under = geometry.band(at: point.y - column.frame.minY)
            .map { column.spaces[$0] }
        let by = fingers.move(
            dx: dx,
            dy: dy,
            at: time,
            row: under.flatMap { $0.scrollsSideways ? $0.id : nil }
        )
        switch fingers.axis {
        case .stack:
            column.offset.jump(
                to: column.offset.x
                    - by / geometry.pitch(at: column.offset.x)
            )
        case .row(let id):
            guard let index = column.index(of: id) else { return }
            let space = column.spaces[index]
            space.pan.jump(to: space.pan.x - by / geometry.scale)
        case .open, .dead: break
        }
    }

    private func letGo(_ column: SpaceOverviewColumn, time: Double) {
        let axis = fingers.axis
        let speed = fingers.end(at: time)
        guard case .row(let id) = axis, let index = column.index(of: id)
        else {
            let pace =
                -speed / column.geometry.pitch(at: column.offset.x)
            let place = Self.landing(column.offset.x, pace)
            column.offset.velocity = min(max(pace, -12), 12)
            return settle(on: place, in: column)
        }
        let space = column.spaces[index]
        let pace = -speed / column.geometry.scale
        let window = nearest(
            to: space.pan.x + pace * SpaceOverviewFingers.carry,
            in: space
        )
        space.pan.velocity = pace
        guard lift == nil, query.isEmpty, let window else {
            space.pan.target = 0
            return
        }
        select(window, in: index, of: column, centring: false)
    }

    /// The window nearest the middle of a row panned to `pan`.
    private func nearest(
        to pan: Double,
        in space: SpaceOverviewSpace
    ) -> WindowID? {
        let reach = space.reach
        let middle =
            min(max(pan, reach.lowerBound), reach.upperBound)
            + space.bounds.width / 2
        return space.windows
            .compactMap { window in
                window.frame.map { (window.id, abs($0.midX - middle)) }
            }
            .min { $0.1 < $1.1 }?.0
    }

    /// Where a throw ends: speed carries on for a moment, then the
    /// nearest place wins, never one against the throw.
    static func landing(_ x: Double, _ speed: Double) -> Int {
        var place = (x + speed * SpaceOverviewFingers.carry).rounded()
        if abs(speed) > 0.5, place == x.rounded(),
            (place - x) * speed < 0
        {
            place += speed > 0 ? 1 : -1
        }
        return Int(place)
    }

    /// Rests on `place`; the ring goes to the Space that comes to rest
    /// in the middle.
    private func settle(on place: Int, in column: SpaceOverviewColumn) {
        column.center(place)
        let index = column.middle
        guard lift == nil, query.isEmpty,
            column.spaces.indices.contains(index),
            column.spaces[index].id != selection?.space
        else { return }
        land(on: index, in: column)
    }

    /// One Space or one window a notch, at most one in 0.12 s.
    private func wheel(
        dx: CGFloat,
        dy: CGFloat,
        at point: CGPoint,
        in column: SpaceOverviewColumn,
        time: Double
    ) {
        guard max(abs(dx), abs(dy)) > 0,
            time - fingers.lastWheel > 0.12
        else { return }
        fingers.lastWheel = time
        guard abs(dx) > abs(dy) else {
            return settle(on: column.middle + (dy < 0 ? 1 : -1), in: column)
        }
        guard lift == nil, query.isEmpty,
            let index = column.geometry.band(
                at: point.y - column.frame.minY
            ),
            let from = column.spaces[index].landing,
            let next = SpaceOverviewStep.next(
                from: from,
                dx < 0 ? .right : .left,
                in: column.spaces[index]
            )
        else { return }
        select(next, in: index, of: column, centring: false)
    }
}
