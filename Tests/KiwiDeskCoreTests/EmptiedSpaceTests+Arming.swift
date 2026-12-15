import Foundation
import Testing

@testable import KiwiDeskCore

/// What arms the emptied-Space record, and the key gate it holds.
extension EmptiedSpaceTests {
    // MARK: removals that arm nothing

    @Test("A Space with a window left raises it and arms nothing")
    func windowLeftArmsNothing() throws {
        let (core, box) = try makeCore()
        add(WindowID(9), pid: 900_005, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        close(in: core)
        #expect(core.desktopYield.emptied == nil)
        #expect(box.yields == 0)
    }

    @Test("⌘H arms nothing, its stand-down's macOS pick stands")
    func hideArmsNothing() throws {
        let (core, box) = try makeCore()
        core.handle(.windowHidden(Self.tile))
        #expect(core.desktopYield.emptied == nil)
        report(in: core, box)
        expectFollowed(core, box)
    }

    @Test("A close on another Space arms nothing")
    func otherSpaceArmsNothing() throws {
        let (core, _) = try makeCore()
        close(Self.hidden, in: core)
        #expect(core.desktopYield.emptied == nil)
    }

    // MARK: the key gate

    /// A shut gate would leave a ⌘Tab unstamped, so dropped.
    @Test("The record holds the key stamp gate open to its end")
    func gateStaysOpen() throws {
        let (core, box) = try makeCore()
        var pending: [(TimeInterval, @MainActor () -> Void)] = []
        core.keyStampGate.schedule = { pending.append(($0, $1)) }
        core.tiler.placements.forgetAll()
        core.keyStampGate.armed = false
        core.keys.setKeyStampGate(open: false)
        core.raiseHandBack.anchorFocus = nil
        core.noteEmptiedSpace(closing: nil)
        #expect(!core.keys.keyPressStamp.gateOpen)  // the tile has it
        core.state.apply(.windowDestroyed(Self.tile, wasMinimized: false))
        core.noteEmptiedSpace(closing: Self.closer)
        #expect(core.keys.keyPressStamp.gateOpen)
        var left = KiwiCore.emptiedSpaceWindow
        while !pending.isEmpty, left > 0 {
            let (delay, body) = pending.removeFirst()
            left -= delay
            box.now += delay
            body()
            #expect(core.keys.keyPressStamp.gateOpen == (left > 1e-6))
        }
        #expect(pending.isEmpty)
    }
}
