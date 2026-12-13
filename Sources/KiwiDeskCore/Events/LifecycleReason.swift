import Foundation

/// Desktop switch settle window duration constant
/// (`KiwiCore+SpaceCommands`, #40).
public enum DesktopSwitch {
    public static let settle: TimeInterval = 1
}

/// What the compositor says about a window that just left the AX
/// list (#1146) — the fact `WindowGoneReason.classify` decides
/// from, in place of the #40 timer that read the PREVIOUS switch
/// for a fast app's departure (#1207's trace).
public enum GonePresence: Sendable, Equatable {
    /// No compositor answer (no SkyLight): the timer decides.
    case unknown(sinceDesktopSwitch: TimeInterval)
    /// The WindowServer hosts the window on no Space.
    case gone
    /// Hosted on `space`; `shown` when some display shows it.
    case hosted(space: SkyLight.SpaceID, shown: Bool)
}

/// Reason classification for window departure from visible set (#40, #913).
public enum WindowGoneReason: String, Sendable {
    case closed
    case minimized
    case vanished
    /// Window application hid explicitly (⌘H, #913).
    case hidden

    /// Whether the window is gone for good, so its per-window
    /// records end with it: the gone handler's and the layout undo
    /// rebase's one answer (#3878). A vanish, a hide or a minimize
    /// comes back under the same id.
    public var endsWindowRecords: Bool { self == .closed }

    /// Whether layout undo takes the window out of its Space's
    /// stored steps (#3601, #3878, #3882): every departure but a
    /// vanish, whose Desktop return the steps cannot see.
    public var leavesStoredSteps: Bool { self != .vanished }

    /// Minimized wins; a window hosted on a user Desktop nobody
    /// shows is one gesture away (`vanished`); hosted nowhere,
    /// or on a Desktop the user is looking at while its app no
    /// longer lists it, it is `closed`. Without a compositor
    /// answer the settle timer decides, as before #1146.
    public static func classify(
        wasMinimized: Bool,
        presence: GonePresence
    ) -> WindowGoneReason {
        if wasMinimized { return .minimized }
        switch presence {
        case .unknown(let sinceDesktopSwitch):
            return sinceDesktopSwitch <= DesktopSwitch.settle
                ? .vanished : .closed
        case .gone:
            return .closed
        case .hosted(_, let shown):
            return shown ? .closed : .vanished
        }
    }
}

/// Reason classification for window entrance into visible set
/// (#40, #2630). More values may be added; a script matches the
/// ones it handles.
public enum WindowAppearReason: String, Sendable {
    case new
    case returned
    case restored
    /// Already open when KiwiDesk began managing it (#2630).
    case existing

    /// Restored, then returned (a remembered Space or a pocket
    /// slot), then `isNew` — the arrival door's answer, nil while
    /// it waits for a create, which defers the reason too.
    public static func classify(
        wasMinimized: Bool,
        hadRememberedSpace: Bool,
        isNew: Bool?
    ) -> WindowAppearReason? {
        if wasMinimized { return .restored }
        if hadRememberedSpace { return .returned }
        return isNew.map { $0 ? .new : .existing }
    }
}
