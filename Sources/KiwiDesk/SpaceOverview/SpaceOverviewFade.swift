/// One opacity on its way to 0 or 1 in a straight line, after a wait:
/// the Space overview's opening and close (#4528).
struct SpaceOverviewFade: Equatable {
    private(set) var x: Double
    private var target: Double
    private var wait = 0.0
    private var duration = 0.0

    init(_ x: Double) {
        self.x = x
        target = x
    }

    mutating func jump(to value: Double) { self = Self(value) }

    mutating func go(to value: Double, over seconds: Double, after: Double = 0)
    {
        target = value
        duration = seconds
        wait = after
    }

    /// Moves on by `dt`; whether it still moves.
    mutating func step(_ dt: Double) -> Bool {
        guard x != target else { return false }
        let left = dt - wait
        wait = max(0, wait - dt)
        guard left > 0 else { return true }
        let by = duration > 0 ? left / duration : 1
        x = target > x ? min(target, x + by) : max(target, x - by)
        return x != target
    }
}
