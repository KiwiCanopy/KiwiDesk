import AppKit
import Foundation

/// The AX presses behind `new_window` and `close_window` — the
/// machine's half, seamed so a test states what the app answered
/// (`makeTestCore` pins both inert). Each walk blocks on another
/// app, so it runs off the main actor and answers on it.
@MainActor
struct WindowActionSeams {
    /// Answers on the main actor whether the press happened.
    typealias Done = @MainActor (Bool) -> Void

    /// Presses `pid`'s New Window row.
    var newWindow: @MainActor (pid_t, @escaping Done) -> Void =
        Self.pressNewWindow

    /// Presses the window's close button.
    var close: @MainActor (AXUIElement, @escaping Done) -> Void =
        Self.pressClose

    /// Presses the window's minimize button (#3854).
    var minimize: @MainActor (AXUIElement, @escaping Done) -> Void =
        Self.pressMinimize

    /// Closes a window no element is registered for, found by its
    /// id among `pid`'s: a minimized one (#3951).
    var closeUntracked: @MainActor (pid_t, WindowID, @escaping Done) -> Void =
        Self.pressCloseUntracked

    /// Closes a window on a Desktop no screen shows through the
    /// element kept of it, which must still name it (#3951).
    var closeAway: @MainActor (AXUIElement, WindowID, @escaping Done) -> Void =
        Self.pressCloseAway

    /// Closes one of KiwiDesk's own windows as its ⌘W does (#3951).
    var closeOwn: @MainActor (WindowID, @escaping Done) -> Void = {
        let window = NSApp.window(withWindowNumber: Int($0.raw))
        window?.performClose(nil)
        $1(window != nil)
    }

    /// Minimizes one of KiwiDesk's own windows (#4528).
    var minimizeOwn: @MainActor (WindowID, @escaping Done) -> Void = {
        let window = NSApp.window(withWindowNumber: Int($0.raw))
        let can = window?.styleMask.contains(.miniaturizable) == true
        if can { window?.miniaturize(nil) }
        $1(can)
    }

    /// Brings one of KiwiDesk's own windows back (#4528).
    var unminimizeOwn: @MainActor (WindowID) -> Void = {
        NSApp.window(withWindowNumber: Int($0.raw))?.deminiaturize(nil)
    }

    /// Hides the app or shows it, never activating it (#3951).
    /// `hide()` answers false for a hide that lands, so neither
    /// answer is read.
    var setHidden: @MainActor (pid_t, Bool) -> Void = { pid, hidden in
        let app = NSRunningApplication(processIdentifier: pid)
        _ = hidden ? app?.hide() : app?.unhide()
    }

    private static func pressNewWindow(
        _ pid: pid_t,
        _ done: @escaping Done
    ) {
        offMain(done) { AXWindowActions.pressNewWindow(pid: pid) }
    }

    private static func pressClose(
        _ element: AXUIElement,
        _ done: @escaping Done
    ) {
        nonisolated(unsafe) let window = element
        offMain(done) { AXWindowActions.pressClose(window) }
    }

    private static func pressCloseUntracked(
        _ pid: pid_t,
        _ id: WindowID,
        _ done: @escaping Done
    ) {
        offMain(done) {
            AXHelper.windows(pid: pid)
                .first { AXHelper.windowID(of: $0) == id }
                .map(AXWindowActions.pressClose) ?? false
        }
    }

    /// The id is read beside the press, off the main actor, so no
    /// other window is closed in its place. An element naming none is
    /// no missing button: the window has gone, or stays and is said to.
    private static func pressCloseAway(
        _ element: AXUIElement,
        _ id: WindowID,
        _ done: @escaping Done
    ) {
        nonisolated(unsafe) let window = element
        offMain(done) {
            AXHelper.windowID(of: window) != id
                || AXWindowActions.pressClose(window)
        }
    }

    private static func pressMinimize(
        _ element: AXUIElement,
        _ done: @escaping Done
    ) {
        nonisolated(unsafe) let window = element
        offMain(done) { AXWindowActions.pressMinimize(window) }
    }

    private static func offMain(
        _ done: @escaping Done,
        _ work: @escaping @Sendable () -> Bool
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            let pressed = work()
            Task { @MainActor in done(pressed) }
        }
    }
}

/// `new_window` and `close_window` (#1518): the window rows' two
/// AX verbs, public so the menu, Lua and the CLI take one path
/// (bars-menus.md). What state can refuse, they refuse at once; what
/// only the AX walk can tell is cued when it answers, since
/// `execute` replies before the walk returns.
extension KiwiCore {
    func newWindow(_ args: [JSONValue]) -> CommandResponse {
        let window: ManagedWindow
        switch actionTarget("new_window", args) {
        case .failure(let refusal): return refusal.response
        case .success(let target): window = target
        }
        pressNewWindowRow(
            window.pid,
            app: window.appRef.listKey,
            activates: true
        ) { [weak self] in
            self?.cueWindowAction(
                .noNewWindow(app: window.appName),
                on: window.id
            )
        }
        return .ok()
    }

    /// Presses `pid`'s New Window row — the one door `new_window` and
    /// KiwiHub's ⌘↩ (#3704) share. A window its App Rule files
    /// elsewhere is followed there, as an Open or Focus launch is
    /// (#1599); a press that opened nothing owes nothing and runs
    /// `none`.
    func pressNewWindowRow(
        _ pid: pid_t,
        app: String?,
        activates: Bool,
        none: @escaping @MainActor () -> Void
    ) {
        if let app { oweLaunchFollow(app) }
        if activates { activateApp(pid) }
        windowActions.newWindow(pid) { [weak self] pressed in
            guard !pressed, let self else { return }
            if let app { launchFollow.forget(pending: app) }
            none()
        }
    }

    func closeWindow(_ args: [JSONValue]) -> CommandResponse {
        if let closed = closeRecorded(args) { return closed }
        switch actionTarget("close_window", args) {
        case .failure(let refusal): return refusal.response
        case .success(let window): return pressClose(window)
        }
    }

    /// Presses `window`'s close button — the one door
    /// `close_window` and a cell plate's close button share
    /// (#3854); KiwiHub's ⌘W is `jumpClose`. A press the app
    /// refuses is cued.
    /// A press on a standing plate marks it, so the app's save
    /// sheet opens the window (#3876).
    func pressClose(_ window: ManagedWindow) -> CommandResponse {
        pressButton(
            window,
            windowActions.close,
            pressing: { markPlateClose(window.id) },
            refused: { [weak self] in
                self?.tiler.dropPlateClose(window.id)
            }
        ) {
            .noCloseButton(window: $0)
        }
    }

    /// Presses `window`'s minimize button, the cell plate's
    /// (#3854), as `pressClose` presses its close button.
    func pressMinimize(_ window: ManagedWindow) -> CommandResponse {
        pressButton(window, windowActions.minimize) {
            .noMinimizeButton(window: $0)
        }
    }

    /// Never one of KiwiDesk's own windows, whose AX walk from a
    /// background queue deadlocks the main actor.
    private func pressButton(
        _ window: ManagedWindow,
        _ press: (AXUIElement, @escaping WindowActionSeams.Done) -> Void,
        pressing: () -> Void = {},
        refused: @escaping @MainActor () -> Void = {},
        refusal: @escaping @MainActor (String) -> WindowActionRefusal
    ) -> CommandResponse {
        guard !EventLoop.isOwnProcess(window.pid) else {
            return .fail("the window is one of KiwiDesk's own")
        }
        guard let element = eventLoop.element(for: window.id) else {
            return .fail("the window has no AX element")
        }
        pressing()
        press(element) { [weak self] pressed in
            guard !pressed, let self else { return }
            refused()
            cueWindowAction(
                refusal(String(windowTitle(window.id).prefix(40))),
                on: window.id
            )
        }
        return .ok()
    }

    /// The named or focused window, never one of KiwiDesk's own:
    /// its Settings window closes itself, and a walk of our own
    /// menu from a background queue deadlocks the main actor.
    func actionTarget(
        _ command: String,
        _ args: [JSONValue]
    ) -> Result<ManagedWindow, ActionRefusal> {
        switch commandTarget(command, args) {
        case .refused(let response):
            return .failure(ActionRefusal(response: response))
        case .window(let id):
            // `commandTarget` answers only a tracked id.
            guard let window = state.windows[id],
                !EventLoop.isOwnProcess(window.pid)
            else {
                return .failure(
                    ActionRefusal(
                        response: .fail(
                            "\(command) does not act on KiwiDesk's "
                                + "own windows"
                        )
                    )
                )
            }
            return .success(window)
        }
    }

    /// Flashes the refusal where `cueWindow(for:)` says; the
    /// sentence names its subject, by title or by kind of window.
    /// Drawn without sound: it lands after the walk, long after
    /// any hotkey fire that asked, and the sound is a fire's.
    func cueWindowAction(
        _ refusal: WindowActionRefusal,
        on target: WindowID
    ) {
        onLog("\(refusal.logReason): w\(target.raw)")
        guard let window = cueWindow(for: target) else { return }
        flashRefusalPill(
            window,
            text: refusal.sentence,
            symbol: refusal.pillSymbol,
            announce: false
        )
    }

    /// The window a refusal about `target` draws on: `target`
    /// where it is drawn — a shown Space, its pill's centre on a
    /// screen, which a park or a scrolled-out slot is not — else
    /// the focused window, which the user is looking at.
    func cueWindow(for target: WindowID) -> WindowID? {
        // A sticky window renders on its render Space, not its
        // home (#1225).
        let renders = state.windows[target].flatMap {
            state.stickyRenderSpace(of: $0)
        }
        let shown =
            (renders ?? state.workspaces.space(of: target)).map {
                state.workspaces.visibleSpaces.contains($0)
            } == true
        let onScreen =
            refusalPillFrame(target).map { frame in
                tiler.allScreenBounds().contains {
                    $0.contains(CGPoint(x: frame.midX, y: frame.midY))
                }
            } == true
        return shown && onScreen ? target : focusedWindowID
    }
}

/// A refusal `Result` can carry.
struct ActionRefusal: Error {
    let response: CommandResponse
}
