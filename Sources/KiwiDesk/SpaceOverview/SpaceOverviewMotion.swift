import Foundation
import KiwiDeskCore

/// One value on its way to a target, critically damped, so nothing in
/// the Space overview (#4528) overshoots.
struct SpaceOverviewMotion: Equatable {
    var x: Double
    var velocity = 0.0
    var target: Double
    let spring: Spring
    /// How close counts as arrived, in the value's own unit.
    let slack: Double

    init(_ x: Double, response: Double = 0.38, slack: Double = 0.0004) {
        self.x = x
        target = x
        spring = Spring(response: response, dampingFraction: 1)
        self.slack = slack
    }

    var isResting: Bool {
        abs(x - target) < slack && abs(velocity) < slack * 10
    }

    mutating func jump(to value: Double) {
        x = value
        target = value
        velocity = 0
    }

    /// Whether it still moves.
    mutating func step(_ dt: Double, still: Bool) -> Bool {
        if !still, !isResting {
            spring.step(
                position: &x,
                velocity: &velocity,
                target: target,
                dt: dt
            )
        }
        guard still || isResting else { return true }
        jump(to: target)
        return false
    }

    /// `x` past `top` or below 0 gives way like a rubber band.
    static func banded(_ x: Double, top: Double) -> Double {
        let room = 1.2
        func give(_ past: Double) -> Double {
            (1 - 1 / (past * 0.55 / room + 1)) * room
        }
        if x < 0 { return -give(-x) }
        return x > top ? top + give(x - top) : x
    }
}
