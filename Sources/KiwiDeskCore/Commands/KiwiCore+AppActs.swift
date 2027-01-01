import Foundation

/// The verbs beside `close_window` for what KiwiHub's and the Space
/// overview's ⌘Q, ⌘H and ⌘M do (#4528, owner ruling 2026-12-25: every
/// act has a verb). The app verbs take a bundle id; what the keys
/// refuse, they refuse.
extension KiwiCore {
    nonisolated static let minimizeWindowCommand = "minimize_window"
    nonisolated static let unminimizeWindowCommand = "unminimize_window"
    nonisolated static let quitAppCommand = "quit_app"
    nonisolated static let hideAppCommand = "hide_app"
    nonisolated static let unhideAppCommand = "unhide_app"

    func windowAction(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "new_window": return newWindow(args)
        case "close_window": return closeWindow(args)
        case Self.minimizeWindowCommand: return minimizeWindow(args)
        case Self.unminimizeWindowCommand: return unminimizeWindow(args)
        default: return .fail("unknown command: \(command)")
        }
    }

    private func minimizeWindow(_ args: [JSONValue]) -> CommandResponse {
        let command = Self.minimizeWindowCommand
        if let parked = minimizedTarget(command, args) {
            return jumpHolds(.window(parked.id))
                ? .ok() : .fail("unknown window: \(parked.id.raw)")
        }
        switch actionTarget(command, args) {
        case .failure(let refusal): return refusal.response
        case .success(let window):
            let target = JumpActTarget.window(window.id, pid: window.pid)
            if let block = jumpActRefusal(.minimize, on: target) {
                return .fail(Self.words(block, window.appName))
            }
            // Still tracked for a beat after a Desktop switch.
            if windowIsAway(window.id) {
                let block = JumpActBlock.minimizeOtherDesktop
                return .fail(Self.words(block, window.appName))
            }
            return pressMinimize(window)
        }
    }

    /// `close_window` on a window known by its record alone, minimized
    /// or on another Desktop, as ⌘W closes one; nil for any other.
    func closeRecorded(_ args: [JSONValue]) -> CommandResponse? {
        let command = "close_window"
        let target: JumpActTarget
        let (app, title): (String, String)
        if let parked = minimizedTarget(command, args) {
            target = .minimizedWindow(parked.id, pid: parked.pid)
            (app, title) = (parked.app, parked.title)
        } else if let away = awayTarget(command, args) {
            target = .window(away.id, pid: away.pid)
            (app, title) = (away.appName, away.title)
        } else {
            return nil
        }
        // A minimize record outlives a window closed from the Dock.
        guard jumpActStands(.close, on: target) else { return nil }
        guard let id = target.window, let pid = target.pid,
            !EventLoop.isOwnProcess(pid)
        else { return Self.refusesOwn(command) }
        if let block = jumpActRefusal(.close, on: target) {
            return .fail(Self.words(block, app))
        }
        jumpClose(target) { [weak self] in
            let name = title.isEmpty ? app : title
            self?.cueWindowAction(
                .noCloseButton(window: String(name.prefix(40))),
                on: id
            )
        }
        return .ok()
    }

    /// Names its window: a minimized one is never the focus.
    private func unminimizeWindow(_ args: [JSONValue]) -> CommandResponse {
        let command = Self.unminimizeWindowCommand
        guard namesWindow(command, args) else {
            return .fail("expected window id")
        }
        if let parked = minimizedTarget(command, args) {
            guard !EventLoop.isOwnProcess(parked.pid) else {
                return Self.refusesOwn(command)
            }
            let target = JumpActTarget.minimizedWindow(
                parked.id,
                pid: parked.pid
            )
            guard jumpActStands(.minimize, on: target) else {
                return .fail("unknown window: \(parked.id.raw)")
            }
            if let block = jumpActRefusal(.minimize, on: target) {
                return .fail(Self.words(block, parked.app))
            }
            jumpMinimize(target) {}
            return .ok()
        }
        switch commandTarget(command, args) {
        case .refused(let response): return response
        case .window: return .ok()
        }
    }

    func appAct(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        guard let bundleID = args.first?.stringValue?.lowercased(),
            !bundleID.isEmpty
        else { return .fail("expected app bundle id") }
        guard let pid = openOrFocus.runningAppPID(bundleID) else {
            return .fail("\(bundleID) is not open")
        }
        // By its process: an app named by its id alone is refused a
        // hide where it has no window.
        let app = JumpActTarget.process(pid)
        let act: JumpAct = command == Self.quitAppCommand ? .quit : .hide
        if let block = jumpActRefusal(act, on: app) {
            return .fail(Self.words(block, bundleID))
        }
        let isHidden = eventLoop.appIsHidden(pid)
        switch command {
        case Self.quitAppCommand: jumpQuit(app)
        case Self.hideAppCommand:
            if !isHidden { jumpHide(app) }
        case Self.unhideAppCommand:
            if isHidden { jumpHide(.hiddenApp(pid)) }
        default: return .fail("unknown command: \(command)")
        }
        return .ok()
    }

    private static func refusesOwn(_ command: String) -> CommandResponse {
        .fail("\(command) does not act on KiwiDesk's own windows")
    }

    private static func words(
        _ block: JumpActBlock,
        _ app: String
    ) -> String {
        switch block {
        case .finder: "Finder stays open"
        case .quitKiwiDesk: "\(quitKiwiDeskCommand) quits KiwiDesk"
        case .hideKiwiDesk: "KiwiDesk cannot be hidden"
        case .notOpen: "\(app) is not open"
        case .noWindows: "\(app) has no window"
        case .appHidden: "\(app) is hidden"
        case .otherDesktop: "go to the window's Desktop to close it"
        case .minimizeOtherDesktop:
            "go to the window's Desktop to minimize it"
        case .restoreOtherDesktop:
            "go to the window's Desktop to bring it back"
        case .fullScreen: "a full-screen window cannot be minimized"
        case .noCloseButton: "the window has no close button"
        case .noMinimizeButton: "the window has no minimize button"
        }
    }
}
