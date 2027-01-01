import KiwiDeskCore

/// Core's reasons a window did not move (#3171), in the panel's
/// words: each states the rule that forbids the act
/// (core-boundaries.md ▸ #3033).
extension DesktopsText {
    static func moveRefusal(_ reason: OverviewMoveRefusal) -> String {
        switch reason {
        case .pocketed:
            L(
                "desktop_overview.refusal.pocketed_keeps_place",
                "Pocketed windows can’t move into a Space"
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
        case .sticky:
            L(
                "desktop_overview.refusal.sticky",
                "Sticky windows keep their Space"
            )
        case .extraWindow:
            JumpRowText.refusal(.extraWindow)
        case .onAnotherDesktop:
            L(
                "desktop_overview.refusal.other_desktop",
                "Windows on another Desktop can’t be moved here"
            )
        case .noLineup:
            L(
                "desktop_overview.refusal.no_lineup",
                "No lineup for these screens has this Space"
            )
        }
    }

    /// Settings and the Shortcuts sheet say it
    /// (`ShortcutGap.noMoves`).
    static var noDesktopBridge: String {
        L(
            "desktop_overview.refusal.no_bridge",
            "This macOS can’t move windows between Desktops"
        )
    }

    /// The footer's sentence where a row has room for the Desktop's
    /// name alone (#4233).
    static func swapRefusal(_ block: JumpSwapBlock) -> String {
        guard case .otherDesktop = block else {
            return JumpRowText.refusal(block)
        }
        return moveRefusal(.onAnotherDesktop)
    }
}
