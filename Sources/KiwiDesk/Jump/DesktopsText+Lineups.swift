import KiwiDeskCore

/// The words of the overview's strip of lineups (#4229).
extension DesktopsText {
    static var stepKeys: String { "⌘← ⌘→" }

    /// The ⌘ numbers that reach a lineup.
    static func digits(_ count: Int) -> String {
        count > 1 ? "⌘1–\(min(count, 9))" : "⌘1"
    }

    static func showLineup(_ key: String) -> String {
        L("desktop_overview.footer.show_lineup", "%1$@ Show lineup", key)
    }

    static func showDirectly(_ key: String) -> String {
        L("desktop_overview.footer.show_directly", "%1$@ Show directly", key)
    }

    /// ⌃⌘ with the digits of `choices`, the first to the last.
    static func choiceKeys(_ choices: [Int]) -> String {
        guard let first = choices.first, let last = choices.last,
            first != last
        else { return "⌃⌘\(choices.first ?? 1)" }
        return "⌃⌘\(first)–\(last)"
    }

    static func chooseLineup(_ keys: String) -> String {
        L("desktop_overview.footer.choose_lineup", "%1$@ Choose lineup", keys)
    }

    /// VoiceOver's action on a Space line, one per lineup (#4472).
    static func lineupAction(_ lineup: String, carrying: Bool) -> String {
        carrying
            ? L(
                "desktop_overview.ax.drop_lineup",
                "Drop & show %1$@",
                lineup
            )
            : L(
                "desktop_overview.ax.move_lineup",
                "Move window & show %1$@",
                lineup
            )
    }

    static var stepLineup: String {
        L("desktop_overview.footer.step_lineup", "%1$@ Step", stepKeys)
    }

    static var toLineups: String {
        L("desktop_overview.footer.lineups", "%1$@ Lineups", stepKeys)
    }

    static var addToProfile: String {
        L(
            "desktop_overview.footer.add_to_profile",
            "%1$@ Add to profile",
            "⌘S"
        )
    }

    /// Why ⌘S cannot add a temporary lineup to the profile (#4234).
    static func addRefusal(_ refusal: KiwiCore.ProfileScopeRefusal) -> String {
        switch refusal {
        case .noProfile:
            L(
                "spaces.add_to_profile.no_profile",
                "Save these Spaces as a profile first"
            )
        case .otherCount:
            lineupReason(.otherScreenCount)
        case .otherScreens:
            L(
                "desktop_overview.lineup.no_setup",
                "This profile has no screen setup for these screens"
            )
        case .movedSpaces:
            L(
                "desktop_overview.lineup.moved_spaces",
                "The profile keeps these Spaces on other screens"
            )
        case .notATemporaryLineup:
            lineupReason(.gone)
        case .held:
            L(
                "desktop_overview.lineup.held",
                "Held Spaces can’t be added to the profile"
            )
        case .declaredElsewhere(let source):
            L(
                "desktop_overview.lineup.declared",
                "%1$@ sets this lineup’s Spaces",
                source
            )
        case .notWritten:
            L(
                "desktop_overview.lineup.not_added",
                "This lineup can’t be added to the profile"
            )
        }
    }

    /// Why a lineup cannot show.
    static func lineupReason(
        _ block: DesktopOverview.LineupBlock
    ) -> String {
        switch block {
        case .noSpace:
            L("desktop_overview.lineup.no_space", "No Space to show")
        case .gone:
            L("desktop_overview.lineup.gone", "This lineup was deleted")
        case .otherScreenCount:
            L(
                "desktop_overview.lineup.other_count",
                "For a different number of screens"
            )
        }
    }

    /// A chip to VoiceOver, heard as a View chip is: "Lineups: Mail,
    /// current".
    static func spoken(_ lineup: DesktopOverview.Lineup) -> String {
        ViewPickText.spoken(
            name: lineup.isTemporary
                ? L(
                    "desktop_overview.ax.temporary_lineup",
                    "%1$@, temporary",
                    lineup.name
                ) : lineup.name,
            isCurrent: lineup.isCurrent,
            refusal: lineup.block.map(lineupReason),
            heading: L("lineups.title", "Lineups")
        )
    }

    /// The selected lineup with its Spaces, which only the outlines
    /// name on screen.
    static func spokenSelection(_ lineup: DesktopOverview.Lineup) -> String {
        L(
            "desktop_overview.ax.lineup",
            "%1$@, Spaces: %2$@",
            spoken(lineup),
            LocalizedList.join(lineup.spaces.map(\.raw))
        )
    }
}
