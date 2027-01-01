import CoreGraphics
import KiwiDeskCore

/// The room the windows of a Space make for the ones in the hand,
/// once the pointer rests (#4528).
extension SpaceOverviewModel {
    /// Counts the wait and the grace; whether anything still moves.
    func stepLift(_ dt: Double, scrolls: Bool) -> Bool {
        guard let lift else { return false }
        var busy = self.lift?.gather.step(dt, still: still) ?? false
        if self.lift?.settled.step(dt) == true { busy = true }
        if lift.room == nil, self.lift?.settled.x == 0 {
            self.lift?.swap = nil
        }
        // What is under the pointer changes with every step of these.
        if scrolls || isScrolling(under: lift.at) {
            closeRoom()
            retarget()
            self.lift?.rested = 0
            return true
        }
        if lift.room != nil {
            guard !isInRoom else {
                self.lift?.away = 0
                return busy
            }
            self.lift?.away += dt
            if lift.away + dt >= SpaceOverviewLift.grace { closeRoom() }
            return true
        }
        guard lift.answer.landing != nil else { return busy }
        self.lift?.rested += dt
        if lift.rested + dt >= SpaceOverviewLift.wait { openRoom() }
        return true
    }

    private func isScrolling(under point: CGPoint) -> Bool {
        guard let column = column(at: point) else { return false }
        return fingers.isTouching(column.display)
            || !column.offset.isResting
            || column.spaces.contains { !$0.pan.isResting }
    }

    /// Whether the pointer is at the landing the room was made for or
    /// in a gap it opened. Making room moves the windows, so what is
    /// drawn is asked for nothing but those gaps.
    var isInRoom: Bool {
        guard let lift, let room = lift.room else { return false }
        if lift.answer.landing == room.landing { return true }
        guard let column = column(at: lift.at),
            let index = column.index(of: room.landing.space)
        else { return false }
        let space = column.spaces[index]
        let point = local(lift.at, of: column)
        return room.placed.contains { id in
            guard let window = space.window(id), !window.isFloating,
                let frame = window.frame
            else { return false }
            return column.geometry.cut(frame, in: index, pan: space.pan.x)
                .insetBy(
                    dx: -SpaceOverviewLift.slack,
                    dy: -SpaceOverviewLift.slack
                )
                .contains(point)
        }
    }
}
