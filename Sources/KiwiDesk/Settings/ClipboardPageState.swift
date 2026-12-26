import Foundation
import KiwiDeskCore

/// What the KiwiHub page holds of the clipboard history (#4167). The
/// settings themselves are Core's alone, read live.
struct ClipboardPageState {
    enum Stored: Equatable {
        case unknown
        /// Not zero: the items are still there.
        case unreadable
        case holds(ClipboardTally)
    }

    var stored = Stored.unknown
    /// Why the settings file cannot be changed, as of the last look:
    /// the file is read once a change, not once a drawing.
    var problem: ClipboardSettingsFailure?
    /// Why the history does not open, nil where it does.
    var reason: ClipboardReading.Reason?
    var question: ClipboardQuestion?
    var failure: ClipboardPageFailure?
    /// A delete is still owed, as of the last look.
    var owesDelete = false
    /// `KiwiCore.knowsClipboardSettings`, as of the last look.
    var knowsSettings = true
    /// Whether the page is on screen; hidden, it counts nothing.
    var isShown = false
    /// Whether the page is drawn: a closed Settings window keeps it.
    var isMounted = false
    /// A count is on its way to a question; no second one starts.
    var isAsking = false
    /// The newest ask: one the page has left never asks.
    var ask = 0
    /// The newest look: an older one still counting is dropped.
    var look = 0
}

/// The last act that did not happen, said under its own row.
enum ClipboardPageFailure: Equatable {
    case turnOn
    case turnOff
    case change
    case defaults
}

/// What the page asks before it deletes.
enum ClipboardQuestion: Equatable {
    /// `held` is nil where the history cannot be read.
    case turnOff(held: ClipboardTally?, favorites: Int)
    /// `going` is nil where the history cannot be read.
    case change(
        ClipboardSettingChange,
        going: ClipboardTally?,
        favoritesFill: Bool
    )
    /// The file was changed by hand, so any change takes up its
    /// time and limit, `next`, and those delete.
    case fileMoved(
        ClipboardSettingChange,
        next: ClipboardSettings,
        going: ClipboardTally
    )
    /// The settings it starts with.
    case defaults(ClipboardSettings)
}
