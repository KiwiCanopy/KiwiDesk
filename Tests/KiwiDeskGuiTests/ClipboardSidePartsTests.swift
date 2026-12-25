import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The rows a long search shows before it ends (#4167).
@Suite("Clipboard side parts (#4167)")
@MainActor
struct ClipboardSidePartsTests {
    private func rig(_ texts: String...) -> ClipboardSideRig {
        ClipboardSideRig(
            texts.enumerated().map {
                ClipboardSideRig.item($1, ago: Double($0) * 60)
            }
        )
    }

    @Test("the start of a long search shows at once and takes a pick")
    func partOfAnAnswer() async {
        let rig = rig("apple", "kiwi 1", "kiwi 2", "kiwi 3")
        await rig.open()
        rig.holdsSearch = true
        rig.model.query = "kiwi"
        await rig.settle()
        // Nothing found yet is no empty answer.
        rig.answer(part: 0, of: "kiwi")
        #expect(rig.rows.count == 4)
        await rig.press(.pick(ClipboardPress()))
        #expect(rig.picked.isEmpty)
        rig.answer(part: 2, of: "kiwi")
        await rig.settle()
        #expect(rig.rows == ["kiwi 1", "kiwi 2"])
        #expect(rig.picked.map(\.0) == [rig.side?.list?.selectedID])
        // The rest leaves the selection where the user moved it.
        rig.model.handle(.step(1), repeated: false)
        await rig.answer()
        #expect(rig.rows == ["kiwi 1", "kiwi 2", "kiwi 3"])
        #expect(rig.selected == "kiwi 2")
        #expect(rig.picked.count == 1)
    }

    @Test("a part for a query typed over is dropped")
    func partOfAnOldQuery() async {
        let rig = rig("apple", "kiwi")
        await rig.open()
        rig.holdsSearch = true
        rig.model.query = "kiwi"
        await rig.settle()
        rig.answer(part: 1, of: "apple")
        rig.model.query = "app"
        await rig.settle()
        #expect(rig.side?.isWaiting == true)
        #expect(rig.rows == ["apple", "kiwi"] || rig.rows == ["apple"])
        await rig.answer()
        #expect(rig.rows == ["apple"])
    }
}
