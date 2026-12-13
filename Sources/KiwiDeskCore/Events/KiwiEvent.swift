import CoreGraphics
import Foundation

/// System events observed and emitted by the `EventLoop`.
public enum KiwiEvent: Sendable {
    case appLaunched(pid: pid_t, name: String, bundleID: String?)
    case appTerminated(pid: pid_t)
    case windowCreated(ManagedWindow)
    /// Window left layout (distinguishes user minimize from window close).
    case windowDestroyed(WindowID, wasMinimized: Bool)
    /// Window hidden because its owner app hid — its own case,
    /// not a `windowDestroyed` flag: the public reason must not
    /// say `closed` (`WindowGoneReason.hidden`), and the
    /// close-return raise stands down, since macOS picks the next
    /// frontmost itself on a hide (#913). A shadow handed back
    /// after it was tracked leaves the same way (#1785): nobody
    /// closed it, and nothing may raise a successor.
    case windowHidden(WindowID)
    case windowMoved(WindowID, CGRect)
    case windowResized(WindowID, CGRect)
    case windowFocused(WindowID)
    case windowTitleChanged(WindowID, String)
    /// Window float classification changed (`EventLoop.reconcile`).
    case windowFloatChanged(WindowID, isFloating: Bool)
    /// Window native fullscreen state changed.
    case windowFullscreenChanged(WindowID, isFullscreen: Bool)
    /// A window became or stopped being a transient overlay — no
    /// ring, no bar row (#300) — as its float verdict's reason
    /// changed: a Dock-less app's guess turned on or off (#2173).
    case windowOverlayChanged(WindowID, isOverlay: Bool)
    /// A tracked window's AX subrole changed (#1788): a window
    /// dropping its title bar in place may now present.
    case windowSubroleChanged(WindowID, subrole: String)
    /// Native tab group active window ID switched in place
    /// (`TabReconciler`, #308).
    case windowRekeyed(WindowID, WindowID)
    case displaysChanged([Display])
    /// Active Mission Control desktop changed (`NativeSpaces`).
    case desktopChanged

    /// Whether event represents a window hide drop
    /// (`EventLoop.closeReturnRaiseStandsDown`, `OwnDialogFocusTests`,
    /// `HiddenAppRaiseTests`, #913, #935).
    public var isHideDrop: Bool {
        if case .windowHidden = self { return true }
        return false
    }

    /// Removed window ID for destroy events (#1007).
    public var goneWindowID: WindowID? {
        if case .windowDestroyed(let id, _) = self { return id }
        return nil
    }

    /// Why a window left, for the departures whose handler arm
    /// classifies nothing: an exit is a close, a hide is a hide
    /// (#3882). A destroy's reason is the gone handler's.
    var impliedGoneReason: WindowGoneReason? {
        switch self {
        case .appTerminated: return .closed
        case .windowHidden: return .hidden
        default: return nil
        }
    }
}
