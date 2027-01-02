/// The window moves of `commands`, their records beside them.
extension APIReference {
    static let windowMoveCommands: [(lua: String, command: String)] =
        [
            ("move_to_space", "move_to_space"),
            ("move_to_space_and_follow", "move_to_space_and_follow"),
            (
                "move_to_space_and_follow_lineup",
                "move_to_space_and_follow_lineup"
            ),
            ("move_to_window", "move_to_window"),
            ("move_to_window_and_follow", "move_to_window_and_follow"),
            ("move_to_display_last", "move_to_display_last"),
            (
                "move_to_display_last_and_follow",
                "move_to_display_last_and_follow"
            ),
            ("move_to_display", "move_to_display"),
            ("move_to_display_and_follow", "move_to_display_and_follow"),
        ]

    static let windowMoveRecords: [String: APIRecord] = [
        "move_to_space": APIRecord(
            "Moves the focused window, or the one a window id "
                + "names, to a Space without following it.",
            .space("space"),
            .window("window", optional: true)
        ),
        "move_to_space_and_follow": APIRecord(
            "Moves the focused window, or the one a window id "
                + "names, to a Space and switches to it.",
            .space("space"),
            .window("window", optional: true)
        ),
        KiwiCore.moveToWindowCommand: APIRecord(
            "Moves the focused or named window directly before or "
                + "after another one; join_before and join_after "
                + "share its column in a scrolling Space.",
            .integer("target"),
            .choice("side", NeighborPlace.self),
            .window("window", optional: true)
        ),
        KiwiCore.moveToWindowFollowingCommand: APIRecord(
            "Moves the focused or named window directly before or "
                + "after another one, or into its column, and goes "
                + "there.",
            .integer("target"),
            .choice("side", NeighborPlace.self),
            .window("window", optional: true)
        ),
        "move_to_display_last": APIRecord(
            "Moves the focused window to the screen you were on "
                + "before, without following it."
        ),
        "move_to_display_last_and_follow": APIRecord(
            "Moves the focused window to the screen you were on "
                + "before and follows it."
        ),
        "move_to_display": APIRecord(
            "Moves the focused window to the nearest screen in a "
                + "direction, without following it.",
            .choice("direction", Direction.self)
        ),
        "move_to_display_and_follow": APIRecord(
            "Moves the focused window to the nearest screen in a "
                + "direction and follows it.",
            .choice("direction", Direction.self)
        ),
    ]
}
