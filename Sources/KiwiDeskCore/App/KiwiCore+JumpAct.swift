import AppKit

/// KiwiHub's ⌘Q, ⌘H, ⌘W and ⌘M (#3951), the Space overview's too
/// (#4528): quit or hide a window's app, close or minimize the window.
/// The panel asks `jumpActRefusal` at the press (#2885) and words what
/// Core names. The verbs are `KiwiCore+AppActs`' and `close_window`.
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
            case .window(let id, _), .minimizedWindow(let id, _):
                guard let away = state.awayWindows[id] else { return nil }
                return away.isUp && awayElement(of: id) != nil
                    ? nil : .otherDesktop
            }
        case .minimize: return minimizeRefusal(target, pid)
        }
    }

    /// Whether `target` is still what the panel read: a window that
    /// left, or was minimized since, is none for `act`.
    public func jumpActStands(
        _ act: JumpAct,
        on target: JumpActTarget
    ) -> Bool {
        guard let id = target.window else { return true }
        switch act {
        case .quit, .hide: return true
        case .close: return jumpHolds(.window(id))
        case .minimize:
            let isOut =
                state.windows[id] != nil || state.awayWindows[id] != nil
            return target.isMinimized
                ? !isOut && jumpHolds(.window(id))
                : isOut || state.isPocketed(id)
        }
    }

    private func minimizeRefusal(
        _ target: JumpActTarget,
        _ pid: pid_t
    ) -> JumpActBlock? {
        switch target {
        case .app, .process:
            return hasExtraWindow(pid) ? .noMinimizeButton : .noWindows
        case .hiddenApp: return .appHidden
        case .minimizedWindow(let id, _):
            // A hidden app shows none of its windows.
            if eventLoop.appIsHidden(pid) { return .appHidden }
            return windowIsAway(id) ? .restoreOtherDesktop : nil
        case .window(let id, _):
            // The ledger alone: the overview's line asks as it draws.
            if state.awayWindows[id] != nil { return .minimizeOtherDesktop }
            return state.windows[id]?.isFullscreen == true
                ? .fullScreen : nil
        }
    }

    /// Whether an app whose Applications row stays has an extra row
    /// (`JumpEntry.isExtra`), so nothing says it has none (#4525).
    private func hasExtraWindow(_ pid: pid_t) -> Bool {
        state.windows.windows(pid: pid).contains {
            $0.isTransientOverlay && jumpPlace($0) != nil
        }
            || state.minimizeOrder.contains { $0.pid == pid && $0.isExtra }
    }

    /// Asks `pid`'s app to quit, as the bars' Quit row does: the app
    /// asks about its own unsaved work, and nothing forces it.
    public func jumpQuit(_ target: JumpActTarget) {
        guard jumpActRefusal(.quit, on: target) == nil,
            let pid = jumpActPID(target)
        else { return }
        onLog("window act: quit pid \(pid)")
        shelves.contextMenus.terminateApp(pid)
    }

    /// Hides the app, or shows a hidden one without activating it.
    public func jumpHide(_ target: JumpActTarget) {
        guard jumpActRefusal(.hide, on: target) == nil,
            let pid = jumpActPID(target)
        else { return }
        let hidden = target.isHiddenApp
        onLog("window act: \(hidden ? "show" : "hide") pid \(pid)")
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
            let id = target.window, let pid = target.pid
        else { return }
        onLog("window act: close w\(id.raw)")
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

    /// Minimizes the window, or brings a minimized one back without
    /// going to it; `refused` runs where it has no button to press.
    public func jumpMinimize(
        _ target: JumpActTarget,
        refused: @escaping @MainActor () -> Void
    ) {
        guard jumpActRefusal(.minimize, on: target) == nil,
            let id = target.window, let pid = target.pid
        else { return }
        if target.isMinimized { return bringBack(id, of: pid) }
        onLog("window act: minimize w\(id.raw)")
        // AppKit's, for the reason `closeOwn` is.
        if EventLoop.isOwnProcess(pid) {
            windowActions.minimizeOwn(id) { if !$0 { refused() } }
        } else if let element = eventLoop.element(for: id) {
            windowActions.minimize(element) { if !$0 { refused() } }
        } else {
            refused()
        }
    }

    /// Un-minimizes `id`, its app left where it is.
    func bringBack(_ id: WindowID, of pid: pid_t) {
        onLog("window act: bring back w\(id.raw)")
        if EventLoop.isOwnProcess(pid) {
            windowActions.unminimizeOwn(id)
        } else {
            openOrFocus.deminiaturize(pid, id)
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
            guard let id = target.window else { return true }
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
        case .minimize:
            guard let id = target.window else { return true }
            // A window that left every store has nothing to minimize.
            return target.isMinimized
                ? state.windows[id] != nil || !jumpHolds(.window(id))
                : state.windows[id] == nil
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
        case .window(_, let pid), .minimizedWindow(_, let pid),
            .hiddenApp(let pid), .process(let pid):
            return eventLoop.processIdentity.runs(pid) ? pid : nil
        case .app(let bundleID):
            return openOrFocus.runningAppPID(bundleID.lowercased())
        }
    }
}
