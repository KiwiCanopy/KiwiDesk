import CoreGraphics

@testable import KiwiDeskCore

/// One whole ⌃⌥ gesture of `dx` points, as the router tells it: a
/// wheel's one notch, or a swipe of 50 ms and its lift. 40 points are
/// one step of a long swipe elsewhere, and a flick where a Scrolling
/// row follows the fingers (#4515).
func scrollSwipe(
    dx: Double,
    input: ScrollGestureEvent.Input = .trackpad
) -> [ScrollGestureEvent] {
    let moves = input == .trackpad ? 10 : 1
    var kinds: [ScrollGestureEvent.Kind] = [.began]
    kinds += Array(repeating: .changed, count: moves)
    if input == .trackpad { kinds.append(.lifted) }
    kinds.append(.ended)
    return kinds.enumerated().map { index, kind in
        ScrollGestureEvent(
            chord: [.control, .option],
            kind: kind,
            input: input,
            delta: CGVector(
                dx: kind == .changed ? dx / Double(moves) : 0,
                dy: 0
            ),
            momentum: false,
            location: .zero,
            time: Double(index) * 0.005
        )
    }
}
