import Foundation

/// The records of the verbs that rename, move or reset what a profile
/// stores (#4362).
extension APIReference {
    static let arrangementRecords: [String: APIRecord] = [
        KiwiCore.renameSpaceCommand: APIRecord(
            "Renames a Space in the live profile, with its windows, "
                + "rules, shortcuts and gestures.",
            .text("space"),
            .text("new_name")
        ),
        KiwiCore.moveSpaceCommand: APIRecord(
            "Moves a Space to a place, from 1, among the live "
                + "profile's own.",
            .text("space"),
            .integer("position")
        ),
        KiwiCore.renameLineupCommand: APIRecord(
            "Renames a lineup in the live profile, with the shortcuts "
                + "and gestures showing it.",
            .text("name"),
            .text("new_name")
        ),
        KiwiCore.moveLineupCommand: APIRecord(
            "Moves a lineup to a place, from 1, among those for as "
                + "many screens.",
            .text("name"),
            .integer("position")
        ),
        "reset_space_overrides": APIRecord(
            "Drops a Space's own layout values, one layout's or all; "
                + "it follows the shared ones again.",
            .text("space"),
            .text("layout", optional: true)
        ),
    ]
}
