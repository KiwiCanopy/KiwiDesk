import CoreGraphics

/// The plates' relayout slides (#4069): a plate moving cells rides
/// the windows' spring, so it lands with the windows of its pass.
/// Pure; `CellPlateOverlay` steps it on a display tick.
struct CellPlateSlides {
    private(set) var flights: [WindowID: FrameAnimation] = [:]

    var isEmpty: Bool { flights.isEmpty }

    /// Slides `id` from `from` to `to`; a slide in flight retargets
    /// and keeps its velocity, as a window's spring does.
    mutating func slide(
        _ id: WindowID,
        from: CGRect,
        to: CGRect,
        spring: Spring
    ) {
        if var flight = flights[id] {
            flight.retarget(to: to, sizing: flight.sizing)
            flights[id] = flight
        } else {
            flights[id] = FrameAnimation(from: from, to: to, spring: spring)
        }
    }

    mutating func cancel(_ id: WindowID) { flights[id] = nil }

    mutating func cancelAll() { flights = [:] }

    /// Ends every slide at once and returns each plate's target.
    mutating func landAll() -> [(WindowID, CGRect)] {
        let landed = flights.map { ($0.key, $0.value.targetFrame) }
        flights = [:]
        return landed
    }

    /// Advances every slide by `dt` and returns each plate's frame;
    /// a slide that lands returns its target and is dropped.
    mutating func step(dt: Double) -> [(WindowID, CGRect)] {
        var frames: [(WindowID, CGRect)] = []
        for id in Array(flights.keys) {
            guard var flight = flights[id] else { continue }
            let landed = flight.step(dt: dt)
            frames.append((id, flight.frame))
            flights[id] = landed ? nil : flight
        }
        return frames
    }
}
