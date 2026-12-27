import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A turn's events owe the open overview one read together (#4347).
/// Panels are ordered in for real, as in `JumpReleasePanelTests`.
@Suite("KiwiHub reads the desk once a turn (#4347)", .serialized)
@MainActor
struct JumpDesktopReadTests {
    typealias Rig = JumpReleasePanelTests.Rig

    private final class Count { var reads = 0 }

    /// The panel up on the overview, its reads counted from here.
    private func open(_ rig: Rig) throws -> Count {
        rig.press("option+tab")
        rig.turn()
        rig.becomeKey()
        rig.draw()
        let model = try #require(rig.controller.currentModel)
        let count = Count()
        model.setScope(.desktops)
        model.desktopsDoors.load = {
            count.reads += 1
            return DesktopsStateTests.overview()
        }
        return count
    }

    private func arrive(_ rig: Rig, _ count: Int) {
        for _ in 0..<count {
            rig.controller.core.bus.emit(
                .windowCreated,
                data: .null,
                luaArgs: []
            )
        }
    }

    /// The next main turn: the owed read, no draw delay.
    private func nextTurn(_ rig: Rig) {
        let due = rig.waits.filter { $0.0 == 0 }
        rig.waits.removeAll { $0.0 == 0 }
        due.forEach { $0.1() }
    }

    @Test("windows arriving in one turn cost one read")
    func oneReadATurn() throws {
        let rig = Rig()
        defer { rig.end() }
        let count = try open(rig)
        rig.controller.core.onDesktopsRead()
        arrive(rig, 3)
        #expect(count.reads == 0)
        nextTurn(rig)
        #expect(count.reads == 1)
        // The next turn's events owe their own.
        arrive(rig, 1)
        nextTurn(rig)
        #expect(count.reads == 2)
    }

    @Test("a window arriving without a Desktop switch reads nothing")
    func noSwitchNoRead() throws {
        let rig = Rig()
        defer { rig.end() }
        let count = try open(rig)
        arrive(rig, 1)
        nextTurn(rig)
        #expect(count.reads == 0)
        rig.controller.core.bus.emit(
            .lineupChange,
            data: .null,
            luaArgs: []
        )
        nextTurn(rig)
        #expect(count.reads == 1)
    }

    @Test("a close in the same turn drops the read")
    func closeDropsIt() throws {
        let rig = Rig()
        defer { rig.end() }
        let count = try open(rig)
        rig.controller.core.onDesktopsRead()
        #expect(rig.controller.owesDesktopRead)
        rig.controller.close()
        #expect(!rig.controller.owesDesktopRead)
        nextTurn(rig)
        #expect(count.reads == 0)
    }
}
