import AppKit

/// KiwiHub's ⌘↩ (#3704): a new window of the picked app, landing in
/// its App Rule's Space, else the "here" Space KiwiHub opened over.
extension KiwiCore {
    /// Why ⌘↩ on `target` would open nothing, nil where it opens;
    /// asked at the press (#2885).
    public func newWindowRefusal(
        _ target: JumpNewWindowTarget
    ) -> JumpOpenBlock? {
        switch target {
        case .process(let pid):
            if EventLoop.isOwnProcess(pid) { return .noNewWindow }
            return eventLoop.processIdentity.runs(pid) ? nil : .notFound
        case .app(let bundleID):
            let id = bundleID.lowercased()
            return openOrFocus.runningAppPID(id) != nil
                ? nil : openAppRefusal(id)
        }
    }

    /// Opens a new window of `target`'s app: its New Window row where
    /// it runs, a launch where it does not; nothing where
    /// `newWindowRefusal` refuses. An app an App Rule places goes to
    /// its Space through the launch follow (#1599); any other's
    /// window arrives in the "here" Space of `area`, made active
    /// first, since switching there for a ruled app would drop the
    /// follow at the switch's own activation. False where it refused
    /// or the app cannot be found.
    @discardableResult
    public func openNewWindow(
        _ target: JumpNewWindowTarget,
        on area: PlacementID? = nil
    ) -> Bool {
        guard newWindowRefusal(target) == nil else { return false }
        return withUserMotion {
            let pid: pid_t?
            let bundleID: String?
            // Keyed as `new_window` keys the follow (#3211): a name
            // where the app has no bundle id.
            let key: String?
            switch target {
            case .process(let process):
                pid = process
                let ref = eventLoop.processIdentity.appAt(process)?.ref
                bundleID = ref?.bundleID?.lowercased()
                key = ref?.listKey
            case .app(let id):
                bundleID = id.lowercased()
                key = bundleID
                pid = openOrFocus.runningAppPID(id.lowercased())
            }
            if !appIsRuled(key), let here = moveHereSpace(in: area) {
                enterMoveHereSpace(here)
            }
            guard let pid else {
                // Not running: the Applications row's launch.
                return bundleID.map { openApp($0) } ?? false
            }
            pressNewAppWindow(pid, bundleID: bundleID, key: key)
            return true
        }
    }

    /// The app's New Window row. One showing no window here is not
    /// activated first, which would switch to a Desktop holding its
    /// windows; without the row it is reopened, as a Dock click does,
    /// and one showing windows is cued.
    private func pressNewAppWindow(
        _ pid: pid_t,
        bundleID: String?,
        key: String?
    ) {
        let shows = showsAnyWindow(openOrFocus.census(pid))
        pressNewWindowRow(pid, app: key, activates: shows) {
            [weak self] in
            guard let self else { return }
            if !shows, let bundleID {
                self.openApp(bundleID)
                return
            }
            guard let window = self.state.windows.windows(pid: pid).first
            else {
                self.onLog("kiwihub: no new window for pid \(pid)")
                return
            }
            self.cueWindowAction(
                .noNewWindow(app: window.appName),
                on: window.id
            )
        }
    }
}

extension KiwiCore {
    /// Whether an App Rule, bare or titled, names a Space for the
    /// windows of the app `key` names, as a rule keys it.
    fileprivate func appIsRuled(_ key: String?) -> Bool {
        guard let app = key else { return false }
        return state.appRules[app] != nil
            || state.titledAppRules.hasRule(app: app)
    }
}

/// What KiwiHub's ⌘↩ opens a new window of (#3704): a listed row's
/// or the strip's process, or an Applications row's app.
public enum JumpNewWindowTarget: Sendable, Equatable {
    case process(pid_t)
    /// A bundle id, running or not.
    case app(String)
}
