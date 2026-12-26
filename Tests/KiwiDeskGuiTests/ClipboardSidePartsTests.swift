import Foundation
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
        rig.model.query = "app"
        await rig.settle()
        rig.answer(part: 1, of: "kiwi", search: 0)
        #expect(rig.side?.isWaiting == true)
        #expect(rig.rows == ["apple", "kiwi"])
        await rig.answer()
        #expect(rig.rows == ["apple"])
    }

    @Test("a change during a search shows at once, and its answer wins")
    func changedMeanwhile() async {
        let rig = rig("apple", "kiwi 1", "kiwi 2", "kiwi 3")
        await rig.open()
        rig.holdsSearch = true
        rig.model.query = "kiwi"
        await rig.settle()
        rig.answer(part: 2, of: "kiwi")
        await rig.press(.delete)
        #expect(rig.rows == ["kiwi 2"])
        await rig.record(ClipboardSideRig.item("kiwi 0", ago: 1))
        #expect(rig.searches == 3)
        // The first search goes on for a while, and nobody listens.
        rig.answer(part: 3, of: "kiwi", search: 0)
        #expect(rig.rows == ["kiwi 2"])
        rig.answer(part: 1, of: "kiwi")
        #expect(rig.rows == ["kiwi 0", "kiwi 2"])
        #expect(rig.selected == "kiwi 2")
        // Its own answer comes last here.
        await rig.answer()
        #expect(rig.rows == ["kiwi 0", "kiwi 2", "kiwi 3"])
    }

    @Test("a query typed ahead of the list shows its first rows too")
    func typedWhileLoading() async {
        let rig = rig("apple", "kiwi 1", "kiwi 2")
        rig.holdsSearch = true
        rig.model.setScope(.clipboard)
        rig.model.query = "k"
        rig.model.query = ""
        rig.model.query = "kiwi"
        await rig.settle()
        #expect(rig.side?.isWaiting == true)
        #expect(rig.rows.isEmpty)
        #expect(rig.side?.isEmptyKnown == false)
        rig.answer(part: 1, of: "kiwi")
        #expect(rig.rows == ["kiwi 1"])
        await rig.answer()
        #expect(rig.rows == ["kiwi 1", "kiwi 2"])
    }

    @Test("a chip that hides the start is no empty answer yet")
    func chipDuringASearch() async {
        let rig = rig("kiwi 1", "kiwi 2")
        await rig.open()
        rig.holdsSearch = true
        rig.model.query = "kiwi"
        await rig.settle()
        rig.answer(part: 1, of: "kiwi")
        #expect(rig.side?.isWaiting == false)
        rig.model.filterClipboard { $0.kinds = [.image] }
        #expect(rig.rows.isEmpty)
        #expect(rig.side?.isWaiting == true)
        #expect(rig.side?.isEmptyKnown == false)
        // ↩ was meant for the images, not for what shows next.
        await rig.press(.pick(ClipboardPress()))
        rig.model.filterClipboard { $0.kinds = [] }
        #expect(rig.rows == ["kiwi 1"])
        await rig.answer()
        #expect(rig.picked.isEmpty)
        rig.model.filterClipboard { $0.kinds = [.image] }
        #expect(rig.side?.isWaiting == false)
    }

    @Test("the empty sentence stays while a further letter is searched")
    func emptyStays() async {
        let rig = rig("apple")
        await rig.open()
        rig.model.query = "k"
        await rig.settle()
        #expect(rig.side?.isEmptyKnown == true)
        rig.holdsSearch = true
        rig.model.query = "ki"
        await rig.settle()
        #expect(rig.side?.isWaiting == true)
        #expect(rig.side?.isEmptyKnown == true)
        await rig.answer()
    }

    @Test("a history that loses its search is read once more, no more")
    func lostSearch() async {
        let rig = rig("kiwi")
        await rig.open()
        rig.losesSearch = true
        rig.model.query = "kiwi"
        await rig.settle()
        #expect(rig.searches == 2)
        // The next change searches again.
        rig.losesSearch = false
        await rig.record(ClipboardSideRig.item("kiwi 0", ago: 1))
        #expect(rig.rows == ["kiwi 0", "kiwi"])
        #expect(rig.side?.isWaiting == false)
    }

    @Test("a history gone during a search says so once")
    func goneDuringASearch() async {
        let rig = rig("kiwi")
        await rig.open()
        rig.holdsSearch = true
        rig.losesSearch = true
        rig.model.query = "kiwi"
        await rig.settle()
        rig.spoken = []
        rig.reading = .unavailable(.key)
        rig.model.clipboardChanged()
        await rig.settle()
        await rig.answer()
        #expect(rig.spoken == [ClipboardText.unavailable(.key)])
    }

    @Test("⌘Z under a query selects the item once the search finds it")
    func undoUnderAQuery() async {
        let rig = rig("kiwi 1", "kiwi 2", "kiwi 3")
        await rig.open()
        rig.model.query = "kiwi"
        await rig.settle()
        rig.model.handle(.step(1), repeated: false)
        await rig.press(.delete)
        #expect(rig.selected == "kiwi 3")
        await rig.press(.undo)
        #expect(rig.selected == "kiwi 2")
        // Moved on before it is found, the selection stays there.
        await rig.press(.delete)
        rig.holdsSearch = true
        await rig.press(.undo)
        rig.model.handle(.step(-1), repeated: false)
        #expect(rig.selected == "kiwi 1")
        await rig.answer()
        #expect(rig.rows == ["kiwi 1", "kiwi 2", "kiwi 3"])
        #expect(rig.selected == "kiwi 1")
    }

    /// Core searches in one order and the list groups in its own; a
    /// row that moved would be another one under ⌘1.
    @Test("each part is the start of the list as it is drawn")
    func searchOrder() async throws {
        let day = 86_400.0
        let items = [0, 0.1, 1, 1.1, 9, 10, 40].enumerated().map {
            ClipboardSideRig.item(
                "kiwi",
                ago: $1 * day,
                favorite: $0 % 3 == 1
            )
        }
        let store = ClipboardStore(
            vault: ClipboardVault(
                machineDirectory:
                    testTemporaryDirectory
                    .appendingPathComponent("kiwi-\(UUID().uuidString)")
            ),
            keys: NoKeys(),
            device: { nil }
        )
        let parts = Parts()
        let answer = try await ClipboardSearch(partsAfter: .zero).matches(
            "kiwi",
            in: items,
            appNames: [:],
            store: store,
            session: 1,
            onPart: { await parts.add($0) }
        )
        let list = ClipboardListState(
            items: items,
            matches: answer,
            now: ClipboardSideRig.now,
            calendar: ClipboardSideRig.calendar
        )
        #expect(list.groupCount == ClipboardGroup.allCases.count)
        #expect(answer.map(\.id) == list.rows.map(\.id))
        #expect(await parts.all.count == items.count)
        for part in await parts.all {
            #expect(part == Array(answer.prefix(part.count)))
        }
    }

    private actor Parts {
        var all: [[ClipboardMatch]] = []
        func add(_ part: [ClipboardMatch]) { all.append(part) }
    }

    /// Every match shows in its row, so no text is opened.
    private struct NoKeys: ClipboardKeyStoring {
        func read() throws -> Data? { nil }
        func create(_ secret: Data) throws -> Data { secret }
        func delete() throws {}
    }
}
