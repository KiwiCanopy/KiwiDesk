import KiwiDeskCore

/// Core's reasons a window did not move (#3171),
/// in the panel's words: each states the rule that forbids the act
/// (core-boundaries.md ▸ #3033).
extension DesktopsText {
    static func moveRefusal(_ reason: OverviewMoveRefusal) -> String {
        switch reason {
        case .pocketed:
            L(
                "desktop_overview.refusal.pocketed",
                "Pocketed windows can’t change Desktop"
            )
        case .pocketWindow:
            L(
                "desktop_overview.refusal.pocket_window",
                "Pocket windows can’t change Desktop"
            )
        case .fullScreen:
            L(
                "desktop_overview.refusal.full_screen_move",
                "Full-screen windows can’t change Desktop"
            )
        case .fullScreenKeepsSpace(let window):
            L(
                "common.move.full_screen_keeps_space",
                "“%1$@” is full screen and can't change Space",
                window
            )
        case .alreadyIn(let window):
            L(
                "common.move.already_in_space",
                "“%1$@” is already in that Space",
                window
            )
        case .followHidden:
            L(
                "desktop_overview.refusal.follow_hidden",
                "Can’t follow a minimized or hidden window"
            )
        case .severalWindows:
            L(
                "common.desktop_move.single_window_apps",
                "Only apps with one window can move to another Desktop"
            )
        case .sticky:
            L(
                "desktop_overview.refusal.sticky",
                "Sticky windows keep their Space"
            )
        case .stillLanding:
            L(
                "desktop_overview.refusal.still_landing",
                "A window moves again once its last move lands"
            )
        case .unreachable:
            refusal(DesktopsRefusal.unreachable)
        case .noDesktopBridge:
            noDesktopBridge
        }
    }

    /// Settings and the Shortcuts sheet say it too
    /// (`DesktopGap.noMoves`).
    static var noDesktopBridge: String {
        L(
            "desktop_overview.refusal.no_bridge",
            "This macOS can’t move windows between Desktops"
        )
    }
}
