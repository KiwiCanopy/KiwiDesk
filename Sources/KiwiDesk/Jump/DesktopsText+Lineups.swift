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

    static var stepLineup: String {
        L("desktop_overview.footer.step_lineup", "%1$@ Step", stepKeys)
    }

    static var toLineups: String {
        L("desktop_overview.footer.lineups", "%1$@ Lineups", stepKeys)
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
            name: lineup.name,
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
