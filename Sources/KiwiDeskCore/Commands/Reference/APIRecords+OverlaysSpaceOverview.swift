import Foundation

/// The Space overview's command records (#4528).
extension APIReference {
    static let spaceOverviewRecords: [String: APIRecord] = [
        "show": APIRecord(
            "Opens the Space overview, a picture of every Space, or "
                + "closes it if it is open."
        ),
        "open_permission": APIRecord(
            "Opens macOS's step to allow live window previews in the "
                + "Space overview."
        ),
        "set_space_size": APIRecord(
            "Sets a Space's height in the Space overview, in points or as "
                + "a \"NN%\" share of the screen's.",
            .number("size")
        ),
        "set_show_names": APIRecord(
            "Shows or hides each Space's name in the Space overview.",
            .boolean("enabled")
        ),
        "set_screens": APIRecord(
            "Sets whether the Space overview opens on every screen or on "
                + "the one under the pointer.",
            .choice("screens", SpaceOverviewScreens.self)
        ),
    ]
}
