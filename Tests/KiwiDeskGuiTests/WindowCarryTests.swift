import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The windows picked up to be dropped elsewhere (#1229, #4528).
@Suite("Window carry (#4528)")
struct WindowCarryTests {
    private let ids = (1...3).map { WindowID(UInt32($0)) }

    private func carrying(_ picked: [WindowID]) -> WindowCarry {
        var carry = WindowCarry()
        for id in picked { carry.toggle(id) }
        return carry
    }

    @Test("picks keep their order, a second press puts one back")
    func order() {
        var carry = carrying([ids[2], ids[0], ids[1]])
        #expect(carry.ids == [ids[2], ids[0], ids[1]])
        carry.toggle(ids[0])
        #expect(carry.ids == [ids[2], ids[1]])
        #expect(carry.isActive)
        carry.cancel()
        #expect(carry == WindowCarry())
    }

    @Test("dragging a picked window takes all, another only itself")
    func drags() {
        let carry = carrying([ids[1], ids[0]])
        #expect(carry.dragged(ids[0]) == [ids[1], ids[0]])
        #expect(carry.dragged(ids[2]) == [ids[2]])
    }

    /// #3624.
    @Test("a search typed during the carry leads it until a pick")
    func query() {
        var carry = WindowCarry()
        carry.noteQuery("a")
        #expect(!carry.queryLeads)
        carry.toggle(ids[0])
        carry.noteQuery("ab")
        #expect(carry.queryLeads)
        carry.toggle(ids[1])
        #expect(!carry.queryLeads)
        carry.noteQuery("abc")
        carry.toggle(ids[0])
        #expect(carry.queryLeads)
        carry.toggle(ids[1])
        #expect(!carry.queryLeads)
    }
}
