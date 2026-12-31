import AppKit

/// KiwiHub's ⌘Q, ⌘H and ⌘W (#3951): quit or hide a row's app, close
/// its window. The panel asks `jumpActRefusal` at the press (#2885)
/// and words what Core names. Neither a Lua nor a CLI verb.
extension KiwiCore {
    /// Why `act` on `target` would do nothing, nil where it acts.
    public func jumpActRefusal(
        _ act: JumpAct,
        on target: JumpActTarget
    ) -> JumpActBlock? {
        guard let pid = jumpActPID(target) else { return .notOpen }
        let own = EventLoop.isOwnProcess(pid)
        switch act {
        case .quit:
            if own { return .quitKiwiDesk }
            let bundle = eventLoop.appRef(of: pid).bundleID
            return Self.mayQuit(pid, bundleID: bundle) ? nil : .finder
        case .hide:
            if own { return .hideKiwiDesk }
            if case .app = target, !hasExtraWindow(pid) { return .noWindows }
            return nil
        case .close:
            switch target {
            case .app, .process:
                return hasExtraWindow(pid) ? .noCloseButton : .noWindows
            case .hiddenApp: return .appHidden
            case .window(let id, _):
                guard let away = state.awayWindows[id] else { return nil }
                return away.isUp && awayElement(of: id) != nil
                    ? nil : .otherDesktop
            }
        }
    }

    /// Whether an app whose Applications row stays has an extra row
    /// (`JumpEntry.isExtra`), so nothing says it has none (#4525).
    private func hasExtraWindow(_ pid: pid_t) -> Bool {
        state.windows.windows(pid: pid).contains {
            $0.isTransientOverlay && jumpNeedsQuery($0) != nil
        }
            || state.minimizeOrder.contains { $0.pid == pid && $0.isExtra }
    }

    /// Asks `pid`'s app to quit, as the bars' Quit row does: the app
    /// asks about its own unsaved work, and nothing forces it.
    public func jumpQuit(_ target: JumpActTarget) {
        guard jumpActRefusal(.quit, on: target) == nil,
            let pid = jumpActPID(target)
        else { return }
        onLog("kiwihub: quit pid \(pid)")
        shelves.contextMenus.terminateApp(pid)
    }

    /// Hides the app, or shows a hidden one without activating it.
    public func jumpHide(_ target: JumpActTarget) {
        guard jumpActRefusal(.hide, on: target) == nil,
            let pid = jumpActPID(target)
        else { return }
        let hidden = target.isHiddenApp
        onLog("kiwihub: \(hidden ? "show" : "hide") pid \(pid)")
        windowActions.setHidden(pid, !hidden)
    }

    /// Presses the window's close button; `refused` runs where the
    /// app gave it none to press, which only the press can tell. No
    /// plate mark (#3876), unlike `pressClose`: opening the window
    /// for its save sheet would leave KiwiHub, and ↩ goes there.
    public func jumpClose(
        _ target: JumpActTarget,
        refused: @escaping @MainActor () -> Void
    ) {
        guard jumpActRefusal(.close, on: target) == nil,
            case .window(let id, let pid) = target
        else { return }
        onLog("kiwihub: close w\(id.raw)")
        // Our own AX tree deadlocks the walk, so AppKit closes it.
        if EventLoop.isOwnProcess(pid) {
            windowActions.closeOwn(id) { if !$0 { refused() } }
        } else if state.awayWindows[id] != nil {
            guard let element = awayElement(of: id) else { return }
            windowActions.closeAway(element, id) { if !$0 { refused() } }
        } else if let element = eventLoop.element(for: id) {
            windowActions.close(element) { if !$0 { refused() } }
        } else {
            // A minimized window is tracked by its record alone.
            windowActions.closeUntracked(pid, id) { if !$0 { refused() } }
        }
    }

    /// Whether `act` has ended what it should, the state the list is
    /// read from included: a quit app's or a hidden one's windows
    /// leave it a beat after the process does.
    public func jumpActLanded(
        _ act: JumpAct,
        on target: JumpActTarget
    ) -> Bool {
        switch act {
        case .close:
            guard case .window(let id, _) = target else { return true }
            oweAwayCheck(id)
            return !jumpHolds(.window(id))
        case .quit:
            guard let pid = target.pid else {
                return jumpActPID(target) == nil
            }
            return !eventLoop.processIdentity.runs(pid)
                && !jumpStillLists(pid)
        case .hide:
            // An Applications row names its app alone (#4525).
            guard let pid = target.pid ?? jumpActPID(target)
            else { return true }
            let up = !state.windows.windows(pid: pid).isEmpty
            let hidden = eventLoop.appIsHidden(pid)
            return target.isHiddenApp ? !hidden && up : hidden && !up
        }
    }

    /// Whether `target` still leads somewhere: false once its window
    /// left every store the list is read from (#4539). A pocketed one
    /// of a hidden app is in its slot alone, and a minimize record is
    /// checked as the list checks it. A native tab re-keyed since the
    /// list was read answers false.
    public func jumpHolds(_ target: JumpEntry.Target) -> Bool {
        guard case .window(let id) = target else { return true }
        if state.windows[id] != nil || state.awayWindows[id] != nil
            || state.isPocketed(id)
        {
            return true
        }
        guard minimizedRecord(id) != nil else { return false }
        return jump.knownWindows()?.contains(id) ?? true
    }

    /// Whether a row of `pid` would still be drawn: each store the
    /// list is gathered from drops a gone app at its own moment.
    private func jumpStillLists(_ pid: pid_t) -> Bool {
        !state.windows.windows(pid: pid).isEmpty
            || state.awayWindows.values.contains { $0.pid == pid }
            || state.minimizeOrder.contains { $0.pid == pid }
            || eventLoop.liveApps(owners: []).contains { $0.pid == pid }
    }

    /// The running process `target` names, nil where none runs.
    private func jumpActPID(_ target: JumpActTarget) -> pid_t? {
        switch target {
        case .window(_, let pid), .hiddenApp(let pid), .process(let pid):
            return eventLoop.processIdentity.runs(pid) ? pid : nil
        case .app(let bundleID):
            return openOrFocus.runningAppPID(bundleID.lowercased())
        }
    }
}

/// What a KiwiHub key does to the selected row (#3951).
public enum JumpAct: Sendable, Equatable, CaseIterable {
    case quit
    /// Hide, or show where the app is hidden.
    case hide
    case close
}

/// What ⌘Q, ⌘H and ⌘W act on: a window row and its process, a
/// hidden app's row, an Applications row's app, or the process of a
/// strip tile with no row.
public enum JumpActTarget: Sendable, Hashable {
    case window(WindowID, pid: pid_t)
    case hiddenApp(pid_t)
    case app(String)
    case process(pid_t)

    /// The process, nil where an app is named by its bundle id.
    public var pid: pid_t? {
        switch self {
        case .window(_, let pid), .hiddenApp(let pid), .process(let pid):
            return pid
        case .app: return nil
        }
    }

    /// Whether ⌘H shows the app rather than hides it.
    public var isHiddenApp: Bool {
        if case .hiddenApp = self { return true }
        return false
    }

    public init(_ entry: JumpEntry) {
        switch entry.target {
        case .window(let id): self = .window(id, pid: entry.pid)
        case .hiddenApp(let pid): self = .hiddenApp(pid)
        }
    }
}

/// Why ⌘Q, ⌘H or ⌘W does nothing (#3951). Core names it; the GUI
/// words it.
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
}
