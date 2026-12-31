import CoreGraphics
import KiwiDeskCore

/// One finger scroll over the Space overview (#4528): which way it
/// went first, and its speed at the end.
struct SpaceOverviewFingers {
    enum Axis: Equatable {
        /// Not decided: 3 pt decide.
        case open
        case stack
        case row(SpaceID)
        /// Sideways over a Space with nothing to scroll.
        case dead
    }

    enum Phase { case began, changed, ended, wheel }

    /// Speed is read over the last 80 ms only: a held finger throws
    /// nothing.
    private static let window = 0.08
    private static let decides: CGFloat = 3
    /// How long a throw's speed carries on before the nearest place
    /// wins, in seconds.
    static let carry = 0.22

    private(set) var axis = Axis.open
    private(set) var display: DisplayID?
    private var sum = CGVector.zero
    private var trail: [(time: Double, by: Double)] = []
    var lastWheel = -1.0

    func isTouching(_ display: DisplayID) -> Bool { self.display == display }

    mutating func begin(on display: DisplayID) {
        self.display = display
        axis = .open
        sum = .zero
        trail = []
    }

    /// The way to go now; `row` names the Space under the pointer that
    /// scrolls sideways. Answers the distance to move by, all of it as
    /// the way is decided.
    mutating func move(
        dx: CGFloat,
        dy: CGFloat,
        at time: Double,
        row: SpaceID?
    ) -> CGFloat {
        sum.dx += dx
        sum.dy += dy
        var by = CGVector(dx: dx, dy: dy)
        if axis == .open {
            guard max(abs(sum.dx), abs(sum.dy)) > Self.decides else {
                return 0
            }
            axis =
                abs(sum.dx) > abs(sum.dy)
                ? row.map(Axis.row) ?? .dead : .stack
            by = sum
        }
        let distance: CGFloat
        switch axis {
        case .stack: distance = by.dy
        case .row: distance = by.dx
        case .open, .dead: return 0
        }
        trail.append((time, distance))
        return distance
    }

    /// Points per second as the fingers lift.
    mutating func end(at time: Double) -> Double {
        display = nil
        let late = trail.filter { time - $0.time < Self.window }
        guard let first = late.first else { return 0 }
        return late.reduce(0) { $0 + $1.by } / max(time - first.time, 0.016)
    }
}
