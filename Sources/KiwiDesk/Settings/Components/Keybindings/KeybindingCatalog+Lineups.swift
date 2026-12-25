import KiwiDeskCore

/// The lineup rows (#3821): one per lineup, and the steps between
/// them, drawn only while there is a lineup or a chord left to see and
/// remove; and the row making one, always drawn (#4234). No default
/// chords.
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

    /// Greyed with `gap` where the screens can show no lineup; its key
    /// can still be recorded.
    static func newLineup(gap: ShortcutGap? = nil) -> NavCommand {
        NavCommand(
            label: "Make a new lineup",
            lua: "KiwiDesk.new_lineup()",
            displayLabel: {
                L("keybinding.new_lineup", "Make a new lineup")
            },
            help: {
                L(
                    "keybinding.new_lineup.help",
                    "Makes one new temporary Space in each area and "
                        + "shows them together. The lineup goes when "
                        + "its Spaces do."
                )
            },
            unavailable: gap
        )
    }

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
