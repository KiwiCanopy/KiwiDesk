import AppKit

/// What last moved the user through Settings: the pointer, or Tab
/// and the app's own statement. A popover hands focus back about half
/// a second after it closes, when the current event says nothing
/// (#4427). `ClickAwayResignsFocus`'s monitor feeds it.
///
/// It remembers across a delay. `ClickBornFocus` asks whether the
/// mouse is acting now, and `SettingsInputSource` whether the key now
/// dispatching moves focus. `isPressing` ends a turn after the press,
/// so a control that focuses something as the button comes up still
/// scrolls, which `ClickBornFocus` would call a click.
@MainActor
final class FocusSource {
    static let shared = FocusSource()

    /// A mouse press came after the last Tab or statement.
    private(set) var isPointer = false
    /// True while a mouse press is being dispatched.
    private(set) var isPressing = false
    /// Counts presses, keys and scrolls.
    private(set) var inputs = 0

    static let watched: NSEvent.EventTypeMask = [
        .leftMouseDown, .rightMouseDown, .otherMouseDown,
        .keyDown, .scrollWheel,
    ]

    func took(_ event: NSEvent) {
        took(
            event.type,
            key: event.type == .keyDown ? event.keyCode : nil
        )
    }

    func took(_ type: NSEvent.EventType, key: UInt16? = nil) {
        inputs += 1
        switch type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            isPointer = true
            isPressing = true
            DispatchQueue.main.async { self.isPressing = false }
        case .keyDown where key == Self.tab:
            isPointer = false
        default:
            // Escape and typing leave the user where they were.
            break
        }
    }

    /// The app is about to give a container focus itself.
    func stated() { isPointer = false }

    /// Whether a container drops focus nobody asked it to take. Not
    /// under VoiceOver, whose cursor follows the focus.
    var refusesContainer: Bool {
        Self.refuses(
            isPointer: isPointer,
            voiceOver: NSWorkspace.shared.isVoiceOverEnabled
        )
    }

    static func refuses(isPointer: Bool, voiceOver: Bool) -> Bool {
        isPointer && !voiceOver
    }

    private static let tab: UInt16 = 48
}
