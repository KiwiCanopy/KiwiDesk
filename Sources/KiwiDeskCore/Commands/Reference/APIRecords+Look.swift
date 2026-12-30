import Foundation

extension APIReference {
    /// The `look.*` verbs (#1685 ▸ Ruling 6b).
    static let lookRecords: [String: APIRecord] = [
        "list": APIRecord(
            "Lists the bundled and saved looks and which one is worn."
        ),
        "current": APIRecord(
            "Returns the worn look's name, styling, colours and each "
                + "path's setter."
        ),
        "apply": APIRecord(
            "Wears a look live, like a setter; it is not stored "
                + "until kept.",
            .text("name")
        ),
        "save": APIRecord(
            "Saves the live look under a new name; refuses a taken "
                + "one.",
            .text("name")
        ),
        "delete": APIRecord(
            "Deletes a saved look; a bundled look cannot be deleted.",
            .text("name")
        ),
        "rename": APIRecord(
            "Renames a saved look; refuses a taken or bundled name.",
            .text("name"),
            .text("new_name")
        ),
        "export": APIRecord(
            "Writes a look file; " + KiwiCore.includeWallpaperFlag
                + " carries its wallpaper too.",
            .text("name"),
            .text("path"),
            .text("flag", optional: true)
        ),
        "import": APIRecord(
            "Saves a look file as a new look; "
                + KiwiCore.includeWallpaperFlag + " takes its wallpaper too.",
            .text("path"),
            .text("flag", optional: true)
        ),
        "show_picker": APIRecord(
            "Opens the look picker on the focused screen, or closes it "
                + "if it is open."
        ),
    ]
    /// The `palette.*` verbs (#4361).
    static let paletteRecords: [String: APIRecord] = [
        "list": APIRecord(
            "Lists the bundled and saved palettes and which are worn."
        ),
        "apply": APIRecord(
            "Paints a palette's colors live, like the color setters; "
                + "not stored until kept.",
            .text("name")
        ),
        "save": APIRecord(
            "Saves the live colors as a new palette; refuses a taken "
                + "name.",
            .text("name")
        ),
        "rename": APIRecord(
            "Renames a saved palette; refuses a taken or bundled name.",
            .text("name"),
            .text("new_name")
        ),
        "delete": APIRecord(
            "Deletes a saved palette; a bundled one cannot be deleted.",
            .text("name")
        ),
        "export": APIRecord(
            "Writes a palette file, as Settings' Export… does.",
            .text("name"),
            .text("path")
        ),
        "import": APIRecord(
            "Saves a palette file as a new palette, under a free name.",
            .text("path")
        ),
    ]
}
