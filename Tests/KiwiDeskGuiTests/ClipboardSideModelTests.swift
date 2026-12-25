import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Clipboard side's acts over a made-up history (#4167).
@Suite("Clipboard side (#4167)")
@MainActor
struct ClipboardSideModelTests {
    private func rig(_ names: String...) -> ClipboardSideRig {
        ClipboardSideRig(names.map { ClipboardSideRig.item($0) })
    }

    @Test("⇥ and a close each let the side go once")
    func bracket() async {
        let rig = rig("a")
        await rig.open()
        #expect(rig.selected == "a")
        rig.model.setScope(.windows)
        #expect(rig.calls == ["enter", "leave"])
        #expect(rig.side == nil)
        await rig.open()
        rig.model.leave()
        #expect(rig.calls == ["enter", "leave", "enter", "leave"])
        // The rows stay for the fade alone.
        #expect(rig.rows == ["a"])
        rig.model.dropClipboard()
        #expect(rig.side == nil)
    }

    @Test("↩ picks the row a query found, never the one before it")
    func pickWaitsForTheQuery() async {
        let rig = rig("apple", "kiwi")
        await rig.open()
        rig.holdsSearch = true
        rig.model.query = "kiwi"
        await rig.settle()
        #expect(rig.rows == ["apple", "kiwi"])
        await rig.press(.pick(ClipboardPress(plain: true)))
        #expect(rig.picked.isEmpty)
        await rig.answer()
        #expect(rig.rows == ["kiwi"])
        #expect(rig.picked.count == 1)
        #expect(rig.picked.first?.0 == rig.side?.list?.selectedID)
        #expect(rig.picked.first?.1 == ClipboardPress(plain: true))
    }

    @Test("a query typed over drops the pick and the old answer")
    func newerQueryWins() async {
        let rig = rig("apple", "kiwi")
        await rig.open()
        rig.holdsSearch = true
        rig.model.query = "app"
        await rig.settle()
        await rig.press(.pick(ClipboardPress()))
        rig.model.query = "kiwi"
        await rig.settle()
        await rig.answer()
        #expect(rig.rows == ["kiwi"])
        #expect(rig.picked.isEmpty)
    }

    @Test("a held key picks, deletes and marks nothing")
    func repeats() async {
        let rig = rig("a", "b")
        await rig.open()
        for key in [ClipboardKey.pick(ClipboardPress()), .delete, .favorite] {
            await rig.press(key, repeated: true)
        }
        #expect(rig.picked.isEmpty)
        #expect(rig.rows == ["a", "b"])
        #expect(rig.side?.list?.rows.contains { $0.item.isFavorite } == false)
    }

    @Test("a delete moves on, and ⌘Z brings the item back selected")
    func deleteAndUndo() async {
        let rig = rig("a", "b", "c")
        await rig.open()
        rig.model.handle(.step(1), repeated: false)
        await rig.press(.delete)
        #expect(rig.rows == ["a", "c"])
        #expect(rig.selected == "c")
        #expect(rig.side?.notice == .deleted)
        #expect(rig.side?.undoes == true)
        await rig.press(.undo)
        #expect(rig.rows == ["a", "b", "c"])
        #expect(rig.selected == "b")
        #expect(rig.side?.notice == nil)
        // Nothing left: the next ⌘Z beeps, then is the field's.
        await rig.press(.undo)
        #expect(rig.deadKeys == 1)
        #expect(rig.side?.undoes == false)
    }

    @Test("typing gives ⌘Z back to the field")
    func typingEndsUndo() async {
        let rig = rig("a", "b")
        await rig.open()
        await rig.press(.delete)
        rig.model.query = "b"
        #expect(rig.side?.undoes == false)
        #expect(rig.side?.notice == nil)
        // Typed while the delete is written: the same.
        rig.holdsDelete = true
        rig.model.query = ""
        await rig.press(.delete)
        rig.model.query = "x"
        await rig.answer()
        #expect(rig.side?.undoes == false)
        #expect(rig.side?.notice == nil)
    }

    @Test("⌘⌫ and ⌘D wait for no query: the row is the last one's")
    func actsRefuseAnOldRow() async {
        let rig = rig("apple", "kiwi")
        await rig.open()
        rig.holdsSearch = true
        rig.model.query = "kiwi"
        await rig.settle()
        await rig.press(.delete)
        await rig.press(.favorite)
        #expect(rig.deadKeys == 2)
        await rig.answer()
        rig.model.query = ""
        #expect(rig.rows == ["apple", "kiwi"])
    }

    @Test("a query that changes under a read loses none of its items")
    func queryUnderARead() async {
        let first = rig("apple")
        first.holdsSearch = true
        first.model.setScope(.clipboard)
        first.model.query = "x"
        await first.settle()
        first.model.query = ""
        await first.answer()
        #expect(first.rows == ["apple"])

        let later = rig("kiwi", "kiwis")
        await later.open()
        later.model.query = "k"
        await later.settle()
        later.holdsSearch = true
        await later.press(.delete)
        later.model.query = "ki"
        await later.answer()
        later.model.query = ""
        await later.settle()
        #expect(later.rows == ["kiwis"])
    }

    @Test("an image brought back reads its thumbnail again")
    func thumbnailAfterUndo() async {
        let image = ClipboardSideRig.item(kind: .image)
        let rig = ClipboardSideRig([image])
        await rig.open()
        rig.model.loadThumbnail(image.id)
        rig.model.loadThumbnail(image.id)
        await rig.press(.delete)
        await rig.press(.undo)
        rig.model.loadThumbnail(image.id)
        await rig.settle()
        #expect(rig.thumbnailAsks == [image.id, image.id])
    }

    @Test("Try Again keeps what was typed and the chips")
    func retryKeepsTheQuery() async {
        let rig = rig("apple", "kiwi")
        rig.reading = .unavailable(.key)
        await rig.open()
        rig.model.query = "kiwi"
        rig.model.handle(.side(1), repeated: false)
        rig.model.retryClipboard()
        rig.reading = .items([ClipboardSideRig.item("kiwi")])
        await rig.settle()
        #expect(rig.side?.query == "kiwi")
        #expect(rig.side?.filters.kinds == [.text])
        #expect(rig.rows == ["kiwi"])
    }

    @Test("⌘D stays on its item, and warns past the limit")
    func favorite() async {
        let old = ClipboardSideRig.item(
            "old",
            ago: 90 * 86_400,
            favorite: true
        )
        let rig = ClipboardSideRig([ClipboardSideRig.item("new"), old])
        await rig.open()
        #expect(rig.selected == "old")
        await rig.press(.favorite)
        #expect(rig.rows == ["new", "old"])
        #expect(rig.selected == "old")
        #expect(rig.side?.notice == .expiring)
        await rig.press(.favorite)
        #expect(rig.rows == ["old", "new"])
        #expect(rig.side?.notice == nil)
    }

    @Test("Esc clears the query and the chips, then closes")
    func escape() async {
        let rig = rig("apple", "kiwi")
        await rig.open()
        rig.model.query = "kiwi"
        rig.model.handle(.side(1), repeated: false)
        await rig.settle()
        #expect(rig.side?.filters.kinds == [.text])
        #expect(rig.rows == ["kiwi"])
        rig.model.handle(.escape, repeated: false)
        await rig.settle()
        #expect(rig.model.query == "")
        #expect(rig.side?.filters.isOn == false)
        #expect(rig.rows == ["apple", "kiwi"])
        #expect(rig.closes == 0)
        rig.model.handle(.escape, repeated: false)
        #expect(rig.closes == 1)
    }

    @Test("without the grant a paste copies")
    func copiesWithoutTheGrant() async {
        let rig = rig("a", "b")
        rig.model.clipboardDoors.pastes = { false }
        await rig.open()
        await rig.press(.quick(1, plain: false))
        #expect(rig.picked.first?.1 == ClipboardPress(copies: true))
        #expect(rig.picked.first?.0 == rig.side?.list?.rows[1].id)
    }

    @Test("a pick that failed says so and keeps KiwiHub open")
    func failedPick() async {
        let rig = rig("a")
        await rig.open()
        rig.pickAnswer = .gone
        let said = rig.spoken.count
        await rig.press(.pick(ClipboardPress()))
        #expect(rig.side?.notice == .gone)
        #expect(rig.spoken.count == said + 1)
        // The next one runs again.
        rig.pickAnswer = nil
        await rig.press(.pick(ClipboardPress()))
        #expect(rig.picked.count == 2)
    }

    /// A locked keychain may answer each ask with a prompt.
    @Test("only ↩ asks a locked history again, and a newer one never")
    func retry() async {
        let rig = rig("a")
        rig.reading = .unavailable(.key)
        await rig.open()
        rig.model.clipboardChanged()
        rig.model.query = "a"
        rig.model.handle(.step(1), repeated: false)
        await rig.settle()
        #expect(!rig.calls.contains("retry"))
        await rig.press(.pick(ClipboardPress()))
        #expect(rig.calls.filter { $0 == "retry" }.count == 1)
        rig.reading = .unavailable(.newerFormat)
        rig.model.clipboardChanged()
        await rig.settle()
        await rig.press(.pick(ClipboardPress()))
        #expect(rig.calls.filter { $0 == "retry" }.count == 1)
        #expect(rig.picked.isEmpty)
    }

    @Test("a recording that stops enters again, once")
    func entersAgain() async {
        let rig = rig("a", "b", "ab")
        await rig.open()
        rig.model.query = "a"
        await rig.settle()
        await rig.press(.delete)
        #expect(rig.side?.undoes == true)
        rig.recording = .stopped
        rig.model.clipboardChanged()
        await rig.settle()
        #expect(rig.calls == ["enter", "enter"])
        // Core's end of the side erased the item for good.
        #expect(rig.side?.undoes == false)
        #expect(rig.side?.query == "a")
        #expect(rig.rows == ["ab"])
        rig.recording = .recording
        rig.model.clipboardChanged()
        await rig.settle()
        #expect(rig.calls == ["enter", "enter"])
        #expect(rig.rows == ["ab"])
    }

    @Test("a delete that ends after ⇥ and back offers no undo")
    func lateDelete() async {
        let rig = rig("a", "b")
        await rig.open()
        rig.holdsDelete = true
        await rig.press(.delete)
        #expect(rig.rows == ["a", "b"])
        rig.model.setScope(.windows)
        await rig.open()
        await rig.answer()
        #expect(rig.rows == ["b"])
        #expect(rig.side?.undoes == false)
        #expect(rig.side?.notice == nil)
    }

    @Test("a pick hands on the hold read at the press")
    func holdFromThePress() async {
        let rig = rig("a")
        await rig.open()
        var hold = 0.4
        rig.model.clipboardDoors.clickHold = { hold }
        rig.model.pickClipboard(ClipboardPress())
        hold = 0
        await rig.settle()
        #expect(rig.holds == [0.4])
    }
}
