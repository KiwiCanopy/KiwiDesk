import Foundation

/// What a key of KiwiHub or of the Space overview does to the selected
/// window or its app (#3951, #4528).
public enum JumpAct: Sendable, Equatable, CaseIterable {
    case quit
    /// Hide, or show where the app is hidden.
    case hide
    case close
    /// Minimize, or bring back where it is minimized.
    case minimize
}

/// What those keys act on: a window and its process, a minimized one,
/// a hidden app's row, an Applications row's app, or the process of a
/// strip tile with no row.
public enum JumpActTarget: Sendable, Equatable {
    case window(WindowID, pid: pid_t)
    /// Its own case, so ⌘M knows which way it went.
    case minimizedWindow(WindowID, pid: pid_t)
    case hiddenApp(pid_t)
    case app(String)
    case process(pid_t)

    /// The process, nil where an app is named by its bundle id.
    public var pid: pid_t? {
        switch self {
        case .window(_, let pid), .minimizedWindow(_, let pid),
            .hiddenApp(let pid), .process(let pid):
            return pid
        case .app: return nil
        }
    }

    /// Whether ⌘H shows the app rather than hides it.
    public var isHiddenApp: Bool {
        if case .hiddenApp = self { return true }
        return false
    }

    /// Whether ⌘M brings the window back rather than minimizes it.
    public var isMinimized: Bool {
        if case .minimizedWindow = self { return true }
        return false
    }

    /// Whether both name one window, minimized or not, or one app;
    /// `==` also tells a minimized window from an open one.
    public func isSame(as other: JumpActTarget) -> Bool {
        if let window { return window == other.window }
        return self == other
    }

    /// The window, nil where the target is an app.
    public var window: WindowID? {
        switch self {
        case .window(let id, _), .minimizedWindow(let id, _): return id
        case .hiddenApp, .app, .process: return nil
        }
    }

    public init(_ entry: JumpEntry) {
        switch entry.target {
        case .window(let id) where entry.status == .minimized:
            self = .minimizedWindow(id, pid: entry.pid)
        case .window(let id): self = .window(id, pid: entry.pid)
        case .hiddenApp(let pid): self = .hiddenApp(pid)
        }
    }
}

/// Why such a key does nothing (#3951). Core names it; the GUI words
/// it.
public enum JumpActBlock: Sendable, Equatable, CaseIterable {
    case notOpen
    /// Finder: macOS starts it again at once.
    case finder
    /// KiwiDesk's Quit is the status item's.
    case quitKiwiDesk
    case hideKiwiDesk
    case noWindows
    case appHidden
    /// On a Desktop no screen shows, where AX lists no window and
    /// KiwiDesk kept no element of this one.
    case otherDesktop
    /// The window has no close button to press, or the row is an
    /// app's whose extra window has its own row (#4525).
    case noCloseButton
    /// The same for ⌘M.
    case noMinimizeButton
    /// Full screen: macOS minimizes no such window.
    case fullScreen
    /// On a Desktop no screen shows, where only a close was measured
    /// to reach a window (#4528).
    case minimizeOtherDesktop
    /// Minimized there: AX lists no such window to bring back.
    case restoreOtherDesktop
}
