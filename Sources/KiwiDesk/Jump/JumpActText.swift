import Foundation
import KiwiDeskCore

/// The words of ⌘Q, ⌘H, ⌘W and ⌘M (#3951, #4528): the hints, a
/// refusal, and what is still there after a press.
@MainActor
enum JumpActText {
    static func keys(_ act: JumpAct) -> String {
        switch act {
        case .quit: "⌘Q"
        case .hide: "⌘H"
        case .close: "⌘W"
        case .minimize: "⌘M"
        }
    }

    static func hint(_ act: JumpAct, reversed: Bool) -> String {
        let keys = keys(act)
        return switch act {
        case .quit: L("jump.footer.quit", "%1$@ Quit", keys)
        case .hide where reversed: L("jump.footer.show", "%1$@ Show", keys)
        case .hide: L("jump.footer.hide", "%1$@ Hide", keys)
        case .close: L("jump.footer.close", "%1$@ Close", keys)
        case .minimize where reversed:
            L("jump.footer.restore", "%1$@ Restore", keys)
        case .minimize: L("jump.footer.minimize", "%1$@ Minimize", keys)
        }
    }

    static func refused(_ block: JumpActBlock) -> String {
        switch block {
        case .notOpen: L("jump.act.not_open", "Not open")
        case .finder: L("jump.act.finder", "Finder stays open")
        case .quitKiwiDesk:
            L("jump.act.quit_kiwidesk", "Quit from the menu bar")
        case .hideKiwiDesk: L("jump.act.hide_kiwidesk", "Can't be hidden")
        case .noWindows: L("jump.act.no_windows", "No windows")
        case .appHidden: L("jump.act.app_hidden", "Show the app first")
        case .otherDesktop:
            L("jump.act.other_desktop", "Go to its Desktop to close it")
        case .noCloseButton: L("jump.act.no_close", "Can't be closed")
        case .noMinimizeButton:
            L("jump.act.no_minimize", "Can't be minimized")
        case .fullScreen:
            L("jump.act.full_screen", "Leave full screen first")
        case .minimizeOtherDesktop:
            L(
                "jump.act.minimize_other_desktop",
                "Go to its Desktop to minimize it"
            )
        case .restoreOtherDesktop:
            L(
                "jump.act.restore_other_desktop",
                "Go to its Desktop to restore it"
            )
        }
    }

    static func refusedSpoken(_ app: String, _ block: JumpActBlock) -> String {
        spoken(app, refused(block))
    }

    private static func spoken(_ app: String, _ says: String) -> String {
        L("jump.act.ax.refused", "%1$@: %2$@", app, says)
    }

    /// A row whose app or window is still there.
    static func stays(_ press: JumpActs.Press) -> String {
        press.act == .close
            ? L("jump.act.not_closed", "Hasn't closed yet")
            : L("jump.act.not_quit", "Hasn't quit yet")
    }

    /// What VoiceOver hears of it, without the footer's key glyphs.
    static func staysSpoken(_ press: JumpActs.Press) -> String {
        spoken(press.app, stays(press))
    }

    /// The footer's line: where to answer the app, then, once it was
    /// asked twice, macOS's own Force Quit, or ⌘Q for a window.
    static func notice(_ press: JumpActs.Press) -> String {
        switch (press.act == .close, press.times > 1) {
        case (false, false):
            L(
                "jump.act.notice.quit",
                "%1$@ hasn't quit yet. It may be asking to save. "
                    + "%2$@ Go to %1$@",
                press.app,
                "↩"
            )
        case (false, true):
            L(
                "jump.act.notice.quit_again",
                "%1$@ still hasn't quit. %2$@ Go to %1$@ · "
                    + "%3$@ Force Quit",
                press.app,
                "↩",
                "⌥⌘Esc"
            )
        case (true, false):
            L(
                "jump.act.notice.close",
                "This window hasn't closed yet. It may be asking to "
                    + "save. %1$@ Go to window",
                "↩"
            )
        case (true, true):
            L(
                "jump.act.notice.close_again",
                "This window still hasn't closed. %1$@ Go to window · "
                    + "%2$@ Quit app",
                "↩",
                "⌘Q"
            )
        }
    }
}
