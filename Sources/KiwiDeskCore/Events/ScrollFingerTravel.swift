import CoreGraphics

/// The fingers' travel in one touch, for a row that follows them
/// (#4515): the axis their first movement names, and how fast they
/// go. Pure; time is `ScrollGestureEvent.time`.
struct ScrollFingerTravel {
    /// Travel before the row follows, in points: a resting hand's
    /// drift stays below it.
    static let slop: CGFloat = 3
    /// How far back the speed looks, in seconds.
    static let window = 0.05
    /// Fingers that rest this long before the lift have no speed.
    static let rest = 0.06

    private var travel = CGVector.zero
    private var horizontal: Bool?
    private var samples: [(time: Double, along: CGFloat)] = []

    /// Takes one delta; answers how far the row moves for it, nil
    /// until the travel passes `slop`, which it then hands whole.
    mutating func feed(_ delta: CGVector, at time: Double) -> CGFloat? {
        guard let horizontal else {
            travel.dx += delta.dx
            travel.dy += delta.dy
            let leads = abs(travel.dx) > abs(travel.dy)
            let run = leads ? travel.dx : travel.dy
            guard abs(run) >= Self.slop else { return nil }
            horizontal = leads
            samples = [(time, run)]
            return run
        }
        let along = horizontal ? delta.dx : delta.dy
        samples.append((time, along))
        samples.removeAll { time - $0.time > Self.window }
        return along
    }

    /// Points per second at `time`, signed as the deltas are.
    func speed(at time: Double) -> CGFloat {
        guard let first = samples.first, let last = samples.last,
            time - last.time < Self.rest, last.time > first.time
        else { return 0 }
        // The first sample's travel lies before its own time.
        let run = samples.dropFirst().reduce(0) { $0 + $1.along }
        return run / CGFloat(last.time - first.time)
    }
}
