import Foundation

/// The KiwiHub command records (#1033).
extension APIReference {
    static let kiwihubActions = [
        "show", "show_last_app", "set_key", "set_side",
        "set_side_order", "set_space_parts", "set_window_rule",
        "remove_window_rule", "set_extra_window_rule",
    ]

    static let kiwihubRecords: [String: APIRecord] = [
        "show": APIRecord(
            "Opens KiwiHub on a side, switches it there, or closes "
                + "it if that side is open.",
            .choice("side", KiwiHubSide.self)
        ),
        "show_last_app": APIRecord(
            "Opens the window switcher on the app used last, or steps "
                + "it to the next app while it is up."
        ),
        "set_key": APIRecord(
            "Sets a second chord for a KiwiHub key (it also scrolls the "
                + "sequence panel); no chord clears it.",
            .choice("key", KiwiHubKey.self),
            .text("combo", optional: true)
        ),
        "set_side": APIRecord(
            "Turns a KiwiHub side on or off; one always stays on, and "
                + "clipboard has its own switch.",
            .choice("side", KiwiHubSide.self),
            .boolean("enabled")
        ),
        "set_side_order": APIRecord(
            "Sets the order of KiwiHub's sides: a table, or one per "
                + "argument; no side restores the default.",
            .choice("sides", KiwiHubSide.self, optional: true)
        ),
        "set_space_parts": APIRecord(
            "Sets which parts show before a Space's ID on KiwiHub's Spaces "
                + "side; none shows the ID alone.",
            .choice("parts", KiwiHubSpacePart.self, optional: true)
        ),
        "set_window_rule": APIRecord(
            "Lists an app's windows, or those titled with the text, "
                + "from the start or only on search.",
            .text("app"),
            .choice("rule", KiwiHubWindowRule.self),
            .text("title", optional: true)
        ),
        "remove_window_rule": APIRecord(
            "Removes one of KiwiHub's window rules.",
            .text("app"),
            .text("title", optional: true)
        ),
        "set_extra_window_rule": APIRecord(
            "Lists picture-in-picture and other extra windows from "
                + "the start or only on search.",
            .choice("rule", KiwiHubWindowRule.self)
        ),
    ]
}
