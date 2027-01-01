import Foundation

/// The records of the verbs that act on KiwiDesk the app (#4364),
/// and of `switch_layer`, the top-level layer verb (#4367).
extension APIReference {
    static let appRecords: [String: APIRecord] = [
        "switch_layer": APIRecord(
            "Makes a defined keybinding layer the active one.",
            .text("name")
        ),
        "open_config_issues": APIRecord(
            "Opens the Config Issues window, as the menu bar does."
        ),
        KiwiCore.openTourCommand: APIRecord(
            "Opens the setup tour, as Settings' own row does."
        ),
        KiwiCore.reportProblemCommand: APIRecord(
            "Opens the prefilled problem report in the browser; it "
                + "attaches no log and sends nothing."
        ),
        KiwiCore.quitKiwiDeskCommand: APIRecord(
            "Quits KiwiDesk once it has answered; refuses while "
                + "Settings holds unsaved edits."
        ),
        KiwiCore.exportLogCommand: APIRecord(
            "Writes KiwiDesk's log to a file, as Settings' log Export… "
                + "does; answers once the file is there.",
            .text("path"),
            .choice("range", LogExport.Choice.self, optional: true)
        ),
        KiwiCore.setLanguageCommand: APIRecord(
            "Sets KiwiDesk's language by its code; system follows the "
                + "Mac's.",
            .text("language")
        ),
        KiwiCore.setAppAppearanceCommand: APIRecord(
            "Sets whether KiwiDesk's windows are light, dark or follow "
                + "the Mac.",
            .choice("appearance", AppearanceChoice.self)
        ),
        KiwiCore.setOpenAtLoginCommand: APIRecord(
            "Sets whether KiwiDesk opens at login; macOS may ask you to "
                + "approve it.",
            .boolean("enabled")
        ),
        KiwiCore.setAutoInstallCommand: APIRecord(
            "Sets whether KiwiDesk installs its updates by itself.",
            .boolean("enabled")
        ),
        KiwiCore.shiftScreensCommand: APIRecord(
            "Shifts the screens in macOS's arrangement so each keeps a "
                + "free bottom corner."
        ),
        KiwiCore.adoptConfigCommand: APIRecord(
            "Moves init.lua's settings, rules and shortcuts into "
                + "Settings; the file keeps them as comments."
        ),
    ]
}
