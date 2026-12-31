import AppKit
import Testing

@testable import KiwiDesk

@Suite("An opener's held modifiers (#3168, #4528)")
struct OpenerModifiersTests {
    @Test("one held from the opener counts once it was let go")
    func latch() {
        var opener = OpenerModifiers()
        #expect(opener.fresh([.control, .command]) == [.control, .command])
        opener.latch([.control, .option, .capsLock])
        #expect(opener.stale == [.control, .option])
        #expect(opener.fresh([.control, .command]) == .command)
        opener.note([.option])
        #expect(opener.fresh([.control, .option]) == .control)
        opener.note([.control])
        #expect(opener.stale.isEmpty)
    }
}
