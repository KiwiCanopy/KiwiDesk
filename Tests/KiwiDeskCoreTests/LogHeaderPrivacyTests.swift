import Foundation
import Testing

@testable import KiwiDeskCore

/// The exported log's header names no app, window title or other
/// text of the user's own, since a log may land in public.
@Suite("Log header privacy")
@MainActor
struct LogHeaderPrivacyTests {
    @Test("KiwiVision's apps and lenses never print their names")
    func visionNamesStayOut() {
        let core = makeTestCore()
        var lens = VisionLens(name: "Tax return")
        lens.apps = ["com.example.ledger"]
        lens.titles = ["com.example.ledger": ["Payslip"]]
        lens.reminder = "Back to work"
        core.setAppWide(persisting: false) {
            $0.visionNeverDimmed = ["com.example.notes"]
            $0.visionLenses = [lens]
        }
        let header = core.logExportHeader
        for text in [
            "com.example.notes", "com.example.ledger", "Tax return",
            "Payslip", "Back to work",
        ] {
            #expect(!header.contains(text), "\(text)")
        }
    }
}
