import Foundation

/// Lineup command records (#3821): the session declarations, the
/// verbs that show one, and the two temporary Space verbs (#4530).
extension APIReference {
    static let lineupRecords: [String: APIRecord] = [
        "define_lineup": APIRecord(
            "Adds a session lineup: cells map C/N or C/N#id to a "
                + "Space, as a table or JSON object.",
            .text("name"),
            .text("cells"),
            .text("options", optional: true)
        ),
        "delete_lineup": APIRecord(
            "Removes a lineup for this session.",
            .text("name")
        ),
        "focus_space_temporary": APIRecord(
            "Goes to the temporary Space used last, then to the next "
                + "one; makes one if none is there."
        ),
        "new_space": APIRecord(
            "Makes a temporary Space next to the current one and "
                + "goes there."
        ),
        "new_lineup": APIRecord(
            "Makes a new temporary Space in each area and shows them "
                + "together as a temporary lineup."
        ),
        "focus_lineup": APIRecord(
            "Shows a lineup, one Space per area, in one switch; "
                + "the focus goes to its focus area or stays.",
            .text("name")
        ),
        "focus_space_and_show_lineup": APIRecord(
            "Switches to a Space and shows a lineup that holds it, in "
                + "one switch.",
            .space("space"),
            .text("lineup", optional: true)
        ),
        "move_to_space_and_follow_lineup": APIRecord(
            "Moves the focused or named window to a Space and shows "
                + "a lineup that holds it.",
            .space("space"),
            .text("lineup", optional: true),
            .window("window", optional: true)
        ),
        "focus_lineup_next": APIRecord(
            "Shows the next lineup for these screens, in definition "
                + "order; wraps unless focus_wrap is off."
        ),
        "focus_lineup_previous": APIRecord(
            "Shows the previous lineup for these screens in "
                + "definition order; wraps unless focus_wrap is off."
        ),
        "focus_lineup_last": APIRecord(
            "Shows the lineup last left, or the one a change of one "
                + "area broke; repeated, it toggles."
        ),
        "focus_space_or_lineup_last": APIRecord(
            "Reverts the last switch, a Space or a whole lineup; "
                + "repeated, it toggles."
        ),
    ]
}
