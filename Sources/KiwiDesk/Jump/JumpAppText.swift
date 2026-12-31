import Foundation
import KiwiDeskCore

/// The words of KiwiHub's Applications section (#3704): its header,
/// a row's state, what VoiceOver hears and a refused open.
@MainActor
enum JumpAppText {
    /// The section's header.
    static var header: String {
        L("jump.section.applications", "Applications")
    }

    /// A row's right-hand label: what ↩ does, a launch or, for a
    /// running app with no window, a Dock-style reopen (#3769).
    static func state(_ app: JumpAppCandidate) -> String {
        app.running
            ? L("jump.app.reopen", "Reopen")
            : L("jump.app.launch", "Launch")
    }

    /// The row as VoiceOver reads it.
    static func spoken(_ app: JumpAppCandidate) -> String {
        if app.hasExtraWindow {
            return L("jump.app.ax.open", "%1$@, application, open", app.name)
        }
        return app.running
            ? L(
                "jump.app.ax.open_no_windows",
                "%1$@, application, open, no windows",
                app.name
            )
            : L(
                "jump.app.ax.not_open",
                "%1$@, application, not open",
                app.name
            )
    }

    /// The reason a refused open shows in the row.
    static func refused(_ block: JumpOpenBlock) -> String {
        switch block {
        case .notFound: L("jump.app.not_found", "Not found")
        case .noNewWindow: L("jump.app.no_new_window", "No new window")
        }
    }

    /// What VoiceOver hears for a refused open.
    static func refusedSpoken(
        _ app: JumpAppCandidate,
        _ block: JumpOpenBlock
    ) -> String {
        refusedSpoken(app.name, block)
    }

    /// What VoiceOver hears for a refused open of `name`'s app.
    static func refusedSpoken(
        _ name: String,
        _ block: JumpOpenBlock
    ) -> String {
        switch block {
        case .notFound:
            L("jump.app.ax.not_found", "Can't open: %1$@", name)
        case .noNewWindow:
            L(
                "jump.app.ax.no_new_window",
                "Can't open a new window: %1$@",
                name
            )
        }
    }

    /// ⌘↩'s hint (#3704).
    static var footerNewWindow: String {
        L("jump.footer.new_window", "%1$@ New window", "⌘↩")
    }

    /// A row's right-hand label while ⌘ alone is held: what ⌘↩
    /// does there (#3769).
    static var rowNewWindow: String {
        L("jump.row.new_window", "%1$@ New window", "↩")
    }

    /// Whether ⌘↩ can open a window of `pid`'s app: never one of
    /// KiwiDesk's own; nil, an Applications row, always can.
    static func opensNewWindow(_ pid: pid_t?) -> Bool {
        pid != ProcessInfo.processInfo.processIdentifier
    }

    /// The VoiceOver action on every row and tile (#3704).
    static var newWindowAction: String {
        L("jump.row.ax.new_window", "Open New Window")
    }

    /// The list's line where neither a window nor an app matches.
    static var noResults: String {
        L("jump.empty.no_results", "No Results")
    }

    /// ↩'s hint while an app row is selected.
    static var footerOpen: String {
        L("jump.footer.open", "%1$@ Open", "↩")
    }
}
