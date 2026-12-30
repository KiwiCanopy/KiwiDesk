import Foundation

extension APIReference {
    /// The `shortcut.*` verbs (#1685 ▸ Ruling 6c).
    static let shortcutRecords: [String: APIRecord] = [
        "list": APIRecord(
            "Lists the live profile's shortcuts: each layer's chords "
                + "and the Lua each one runs."
        ),
        "set": APIRecord(
            "Binds a chord to a command, its arguments a list or one "
                + "by one; a layer follows the list.",
            .text("chord"),
            .text("command"),
            .text("arguments", optional: true),
            .text("layer", optional: true)
        ),
        "list_groups": APIRecord(
            "Lists the shortcut groups: the built-in ones by token "
                + "and every group a shortcut makes."
        ),
        "remove": APIRecord(
            "Unbinds a chord, in the default layer or the one named; "
                + "saved at once.",
            .text("chord"),
            .text("layer", optional: true)
        ),
        "remove_sequence": APIRecord(
            "Removes the whole key sequence a leader chord opens in "
                + "a layer; saved at once.",
            .text("leader"),
            .text("layer", optional: true)
        ),
        "set_sequence_key": APIRecord(
            "Binds a command to a sequence path's last key (w,h); a "
                + "layer follows the argument list.",
            .text("leader"),
            .text("path"),
            .text("command"),
            .text("arguments", optional: true),
            .text("layer", optional: true)
        ),
        "name_sequence_key": APIRecord(
            "Names a sequence's leader (empty path) or branch and sets "
                + "its symbol, null leaving it; saved at once.",
            .text("leader"),
            .text("path"),
            .text("name"),
            .text("symbol", optional: true),
            .text("layer", optional: true)
        ),
        "restore_defaults": APIRecord(
            "Restores the default layer's shortcuts, for the live "
                + "profile or every one; saved at once.",
            .choice("reach", EditReach.self, optional: true)
        ),
        "remove_sequence_key": APIRecord(
            "Removes one key of a key sequence, with every key under "
                + "it; saved at once.",
            .text("leader"),
            .text("path"),
            .text("layer", optional: true)
        ),
    ]
}
