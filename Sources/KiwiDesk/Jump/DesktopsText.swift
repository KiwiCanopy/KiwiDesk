import KiwiDeskCore

/// The Desktops side's words (#1229): its hints, its refusals and
/// what VoiceOver hears. Core names; this narrates (#96).
@MainActor
enum DesktopsText {
    static var empty: String { L("desktop_overview.line.empty", "Empty") }

    static var unfiled: String {
        L("desktop_overview.line.unfiled", "Not in a Space yet")
    }

    /// The panel's VoiceOver action for ⌘, (#1229 ▸ Footer).
    static var editInSettings: String {
        L("desktop_overview.ax.edit_in_settings", "Edit in Settings")
    }

    static var main: String { L("desktop_overview.screen.main", "main") }

    /// An area group's header and its name to VoiceOver (#3572): the
    /// user's name, else its position; nil where it has neither.
    static func area(_ area: DesktopOverview.Area) -> String? {
        area.name ?? area.position.map(ScreenAreaWords.position)
    }

    static func space(_ id: SpaceID) -> String {
        L("desktop_overview.line.space", "Space %1$@", id.raw)
    }

    /// The footer's tray while windows ride along.
    static func moving(_ count: Int) -> String {
        L("desktop_overview.tray", "Moving windows: %1$d", count)
    }

    // MARK: Hints

    static var jump: String {
        L("desktop_overview.footer.jump", "%1$@ Jump", "↩")
    }

    static var moveThere: String {
        L(
            "desktop_overview.footer.move_there",
            "%1$@ Move window there",
            "⇧↩"
        )
    }

    static var moveFollow: String {
        L(
            "desktop_overview.footer.move_follow",
            "%1$@ Move window & follow",
            "⌃↩"
        )
    }

    static var moveHere: String {
        L("desktop_overview.footer.move_here", "%1$@ Move here", "⇧↩")
    }

    static var swapHere: String {
        L("desktop_overview.footer.swap_here", "%1$@ Swap here", "⌥↩")
    }

    static var openSpace: String {
        L("desktop_overview.footer.open_space", "%1$@ Open Space", "⌘↓")
    }

    static var back: String { back("⌘↑") }

    static func back(_ key: String) -> String {
        L("desktop_overview.footer.back", "%1$@ Back", key)
    }

    static var pickUp: String {
        L("desktop_overview.footer.pick_up", "%1$@ Pick up", "⌘↩")
    }

    static var putBack: String {
        L("desktop_overview.footer.put_back", "%1$@ Put back", "⌘↩")
    }

    static var drop: String {
        L("desktop_overview.footer.drop", "%1$@ Drop", "↩")
    }

    static var dropFollow: String {
        L(
            "desktop_overview.footer.drop_follow",
            "%1$@ Drop & follow",
            "⌃↩"
        )
    }

    /// ⌃⌘↩ outside a Space (#4472): `lineup` by name while the keys
    /// are held, nil before.
    static func moveLineup(_ lineup: String?) -> String {
        guard let lineup else {
            return L(
                "desktop_overview.footer.move_lineup",
                "%1$@ Move window & show lineup",
                "⌃⌘↩"
            )
        }
        return L(
            "desktop_overview.footer.move_lineup_named",
            "%1$@ Move window & show %2$@",
            "⌃⌘↩",
            lineup
        )
    }

    /// ⌃⌘↩ while windows ride along.
    static func dropLineup(_ lineup: String?) -> String {
        guard let lineup else {
            return L(
                "desktop_overview.footer.drop_lineup",
                "%1$@ Drop & show lineup",
                "⌃⌘↩"
            )
        }
        return L(
            "desktop_overview.footer.drop_lineup_named",
            "%1$@ Drop & show %2$@",
            "⌃⌘↩",
            lineup
        )
    }

    static var cancel: String {
        L("desktop_overview.footer.cancel", "%1$@ Cancel", "Esc")
    }

    // MARK: Refusals

    /// Each refusal states the rule that forbids the act
    /// (core-boundaries.md ▸ #3033).
    static func refusal(_ refusal: DesktopsRefusal) -> String {
        switch refusal {
        case .carryBlocked(_, .fullScreen):
            return L(
                "desktop_overview.refusal.full_screen_window",
                "Full-screen windows can’t be picked up"
            )
        case .emptySpace:
            return L(
                "desktop_overview.refusal.empty",
                "This Space has no windows"
            )
        case .noSpace:
            return L(
                "desktop_overview.refusal.no_space",
                "Windows can only move into a Space"
            )
        case .nothingYours:
            return L(
                "desktop_overview.refusal.nothing_yours",
                "There is no window of yours to move"
            )
        case .alreadyThere:
            return L(
                "desktop_overview.refusal.already_in_space",
                "The windows you picked up are already in that Space"
            )
        case .noLineup:
            return moveRefusal(.noLineup)
        case .notInLineup(let id, let lineup):
            return L(
                "desktop_overview.refusal.not_in_lineup",
                "%1$@ is not in the lineup “%2$@”",
                space(id),
                lineup
            )
        }
    }

    /// A window that did not move at a drop.
    static func notMoved(_ window: DesktopOverview.Window) -> String {
        let name = window.title.isEmpty ? window.app : window.title
        return L(
            "desktop_overview.refusal.not_moved",
            "“%1$@” did not move",
            name
        )
    }

    /// A window's name on its line: its title, else its app's.
    static func title(of window: DesktopOverview.Window) -> String {
        window.title.isEmpty ? window.app : window.title
    }
}
