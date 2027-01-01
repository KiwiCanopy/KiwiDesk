import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Windows on a window rule's `never` (#4539) in KiwiHub's list: Core
/// hands them beside the rows, and only these readers look.
@MainActor
@Suite("Windows left out of Jump to window (#4539)")
struct JumpLeftOutTests {
    private let mail = JumpListTests.row(1, "Mail")
    private let notes = JumpListTests.row(2, "Notes")

    private func snapshot(
        _ rows: [JumpEntry],
        leftOut: [JumpEntry] = [],
        yours: JumpEntry? = nil
    ) -> JumpSnapshot {
        JumpSnapshot(
            entries: rows,
            leftOut: leftOut,
            here: "1",
            hereIcon: nil,
            yours: yours
        )
    }

    @Test("an empty list says there is no other window only if so")
    func emptyText() {
        LocalizationManager.shared.select("en")
        for (leftOut, text) in [
            ([], "No other windows"), ([mail], "No open windows match"),
        ] {
            let model = JumpModel(
                snapshot: snapshot([], leftOut: leftOut),
                icons: [:],
                rowCap: 6
            )
            #expect(model.emptyText == text)
        }
    }

    @Test("a re-read keeps the greyed window you left, and hands them on")
    func refresh() {
        let fresh = snapshot([notes], leftOut: [mail])
        let again = snapshot([notes], yours: mail).refreshed(by: fresh)
        #expect(again.yours?.target == mail.target)
        #expect(again.entries.map(\.target) == [notes.target])
        #expect(again.leftOut.map(\.target) == [mail.target])
        let dropped = again.dropping([notes.target])
        #expect(dropped.leftOut.map(\.target) == [mail.target])
    }
}
