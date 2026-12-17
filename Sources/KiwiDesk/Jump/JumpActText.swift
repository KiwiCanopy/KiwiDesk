import Foundation
import KiwiDeskCore

/// The words of ⌘Q, ⌘H and ⌘W (#3951): the footer's hints, a row's
/// refusal, and what is still there after a press.
@MainActor
enum JumpActText {
    static func hint(_ act: JumpAct, shows: Bool) -> String {
        switch act {
        case .quit: L("jump.footer.quit", "%1$@ Quit", "⌘Q")
        case .hide where shows: L("jump.footer.show", "%1$@ Show", "⌘H")
        case .hide: L("jump.footer.hide", "%1$@ Hide", "⌘H")
        case .close: L("jump.footer.close", "%1$@ Close", "⌘W")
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
