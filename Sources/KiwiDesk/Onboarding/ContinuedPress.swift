import AppKit

/// Refuses the rest of a press for a button that takes another's
/// place on that press (#3959). Refuses each event once:
/// `currentEvent` is the last one retrieved, so an accessibility
/// press, which has none of its own, reads an old click again.
struct ContinuedPress {
    private var refused: TimeInterval?

    mutating func refuses(_ event: NSEvent?) -> Bool {
        guard let event, event.continuesPress,
            event.timestamp != refused
        else { return false }
        refused = event.timestamp
        return true
    }
}

extension NSEvent {
    /// Whether this event belongs to a press already made: a later
    /// click of a double-click, or the repeat of a held key. Two
    /// quick presses of a key are two presses.
    var continuesPress: Bool {
        // `clickCount` and `isARepeat` raise on any other type.
        switch type {
        case .leftMouseDown, .leftMouseUp: clickCount > 1
        case .keyDown: isARepeat
        default: false
        }
    }
}
