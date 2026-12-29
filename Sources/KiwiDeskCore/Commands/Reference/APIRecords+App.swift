import Foundation

/// The records of the verbs that act on KiwiDesk the app (#4364).
extension APIReference {
    static let appRecords: [String: APIRecord] = [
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
        KiwiCore.quitAppCommand: APIRecord(
            "Quits KiwiDesk once it has answered; refuses while "
                + "Settings holds unsaved edits."
        ),
        KiwiCore.exportLogCommand: APIRecord(
            "Writes KiwiDesk's log to a file, as Settings' log Export… "
                + "does; answers once the file is there.",
            .text("path"),
            .choice("range", LogExport.Choice.self, optional: true)
        ),
    ]
}
