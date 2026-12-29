import Foundation

/// The records of the verbs that act on KiwiDesk the app (#4364).
extension APIReference {
    static let appRecords: [String: APIRecord] = [
        KiwiCore.exportLogCommand: APIRecord(
            "Writes KiwiDesk's log to a file, as Settings' log Export… "
                + "does; answers once the file is there.",
            .text("path"),
            .choice("range", LogExport.Choice.self, optional: true)
        )
    ]
}
