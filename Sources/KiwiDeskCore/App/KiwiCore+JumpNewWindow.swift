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
                || openOrFocus.resolves(id) ? nil : .notFound
        }
    }

    /// Opens a new window of `target`'s app: its New Window row where
    /// it runs, a launch where it does not. The "here" Space of
    /// `area` becomes active first, so the window arrives there; an
    /// App Rule's Space takes it through the launch follow (#1599).
    /// False where the app cannot be found.
    @discardableResult
    public func openNewWindow(
        _ target: JumpNewWindowTarget,
        on area: PlacementID? = nil
    ) -> Bool {
        withUserMotion {
            let pid: pid_t?
            let bundleID: String?
            switch target {
            case .process(let process):
                pid = process
                bundleID = eventLoop.processIdentity.appAt(process)?
                    .ref.bundleID?.lowercased()
            case .app(let id):
                bundleID = id.lowercased()
                pid = openOrFocus.runningAppPID(id.lowercased())
            }
            if let here = moveHereSpace(in: area) {
                enterMoveHereSpace(here)
            }
            guard let pid else {
                // Not running: the Applications row's launch.
                return bundleID.map { openApp($0) } ?? false
            }
            pressNewAppWindow(pid, bundleID: bundleID)
            return true
        }
    }

    /// The app's New Window row. One showing no window here is not
    /// activated first, which would switch to a Desktop holding its
    /// windows; without the row it is reopened, as a Dock click does,
    /// and one showing windows is cued.
    private func pressNewAppWindow(_ pid: pid_t, bundleID: String?) {
        let census = openOrFocus.census(pid)
        let shows = census.visible + census.minimized.count > 0
        pressNewWindowRow(pid, app: bundleID, activates: shows) {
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

/// What KiwiHub's ⌘↩ opens a new window of (#3704): a listed row's
/// or the strip's process, or an Applications row's app.
public enum JumpNewWindowTarget: Sendable, Equatable {
    case process(pid_t)
    /// A bundle id, running or not.
    case app(String)
}
