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
        // From an empty Space, where no focus stops the arm first.
        close(in: core)
        core.desktopYield.emptied = nil
        close(Self.hidden, in: core)
        #expect(core.desktopYield.emptied == nil)
    }

    @Test("An honored report ends the record")
    func honoredReportEndsIt() throws {
        let (core, box) = try makeCore()
        close(in: core)
        add(WindowID(8), pid: 900_004, to: 4, in: core)
        report(WindowID(8), in: core, box)
        report(in: core, box)
        expectFollowed(core, box)
    }

    @Test("A raise of KiwiDesk's from before the close spares nothing")
    func olderRaiseSparesNothing() throws {
        let (core, box) = try makeCore()
        core.stampSelfRaise(Self.hidden, now: box.now)
        box.now += 0.1
        close(in: core)
        box.now += 0.1
        report(in: core, box)
        expectStayed(core, box)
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
        core.noteEmptiedSpace(closing: nil, at: core.wallClock())
        #expect(!core.keys.keyPressStamp.gateOpen)  // the tile has it
        core.state.apply(.windowDestroyed(Self.tile, wasMinimized: false))
        core.noteEmptiedSpace(closing: Self.closer, at: core.wallClock())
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

    // MARK: rarer readings of a report

    @Test("A window KiwiDesk's own GUI just fronted is honored")
    func ownFrontIsHonored() throws {
        let (core, box) = try makeCore()
        close(in: core)
        box.now += 0.1
        core.noteOwnFront(number: Int(Self.hidden.raw))
        report(in: core, box)
        expectFollowed(core, box)
    }

    /// macOS picks nothing over KiwiDesk's own dialog (#935).
    @Test("An exit beneath KiwiDesk's own dialog arms nothing")
    func exitBeneathADialog() throws {
        let (core, _) = try makeCore()
        core.eventLoop.ownKeyWindow = {
            OwnKeyWindowReading(number: 1, isDialog: true)
        }
        core.quitApp(Self.closer)
        #expect(core.desktopYield.emptied == nil)
    }

    @Test("A tab re-key between the early report and the close")
    func earlyReportFollowsARekey() throws {
        let (core, box) = try makeCore()
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        report(in: core, box)
        core.handle(.windowRekeyed(Self.hidden, WindowID(30)))
        box.now += 0.02
        close(in: core)
        expectStayed(core, box)
        #expect(core.state.workspaces[SpaceID(3)]?.focused == WindowID(30))
    }

    /// A report no newer key was noted for (a latched move) is not
    /// the one standing, so the one standing is left alone.
    @Test("An early report that is not the standing key stays")
    func otherStandingKeyStays() throws {
        let (core, box) = try makeCore()
        add(WindowID(7), pid: 900_006, to: 4, in: core)
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        report(in: core, box)
        core.moveLatch.stamp(WindowID(7), at: Date())
        report(WindowID(7), in: core, box)
        try #require(core.newerKey == Self.hidden)
        box.now += 0.02
        close(in: core)
        #expect(core.newerKey == Self.hidden)
        #expect(box.yields == 0)
    }
}
