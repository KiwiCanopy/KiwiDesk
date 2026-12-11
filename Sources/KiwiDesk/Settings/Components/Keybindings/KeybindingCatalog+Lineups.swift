import KiwiDeskCore

/// The lineup rows (#3821): one per lineup, and the steps between
/// them. No default chords; drawn only while there is a lineup, or a
/// chord left to see and remove.
extension KeybindingCatalog {
    /// The row showing the lineup `name`, wearing its icon.
    static func showLineup(
        _ name: String,
        icon: String? = nil
    ) -> NavCommand {
        NavCommand(
            label: LineupLuaArg.label(name),
            lua: LineupLuaArg.focus(name),
            icon: icon,
            displayLabel: {
                L("keybinding.show_lineup", "Show lineup %1$@", name)
            }
        )
    }

    static let lineupStepRows: [NavCommand] = [
        NavCommand(
            label: "Show previous lineup",
            lua: "KiwiDesk.focus_lineup_previous()",
            displayLabel: {
                L("keybinding.lineup_previous", "Show previous lineup")
            }
        ),
        NavCommand(
            label: "Show next lineup",
            lua: "KiwiDesk.focus_lineup_next()",
            displayLabel: {
                L("keybinding.lineup_next", "Show next lineup")
            }
        ),
        NavCommand(
            label: "Show last lineup",
            lua: "KiwiDesk.focus_lineup_last()",
            displayLabel: {
                L("keybinding.lineup_last", "Show last lineup")
            }
        ),
        spaceOrLineupLastRow,
    ]

    static let spaceOrLineupLastRow = NavCommand(
        label: "Show last Space or lineup",
        lua: "KiwiDesk.focus_space_or_lineup_last()",
        displayLabel: {
            L(
                "keybinding.lineup_or_space_last",
                "Show last Space or lineup"
            )
        }
    )

    /// Whether the step rows are drawn: a lineup to step to, or a
    /// chord bound to one of them.
    static func offersLineupSteps(
        lineups: [String],
        bindings: [KeyBinding]
    ) -> Bool {
        let steps = Set(lineupStepRows.map(\.lua))
        return !lineups.isEmpty
            || bindings.contains { steps.contains($0.lua) }
    }
}
