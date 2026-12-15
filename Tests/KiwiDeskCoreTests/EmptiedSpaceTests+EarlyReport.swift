import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// On a ⌘Q macOS reports the next window before the closed one is
/// seen gone (7 of 8 rounds, 2026-12-16), so the report is honored
/// first and taken back at the removal.
extension EmptiedSpaceTests {
    @Test("A report ahead of an exited app's close is taken back")
    func earlyReportIsTakenBack() throws {
        let (core, box) = try makeCore()
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        report(in: core, box)
        try #require(core.deferred.task(for: .focusFollow) != nil)
        box.now += 0.03
        close(in: core)
        expectStayed(core, box)
        box.now += 0.15
        report(in: core, box)
        expectStayed(core, box)
    }

    @Test("The closing app's own window ahead of it is taken back")
    func earlySiblingIsTakenBack() throws {
        let (core, box) = try makeCore(.sameApp)
        report(in: core, box)
        box.now += 0.01
        close(in: core)
        expectStayed(core, box)
    }

    /// An app that closes a panel as the user leaves it runs on.
    @Test("A running app's close behind a switch takes nothing back")
    func leftAppTakesNothingBack() throws {
        let (core, box) = try makeCore()
        report(in: core, box)
        box.now += 0.03
        close(in: core)
        expectFollowed(core, box)
        // A lazy app's duplicate must not undo the switch either.
        box.now += 0.12
        report(in: core, box)
        expectFollowed(core, box)
    }

    @Test(
        "A press or click since the early report stands",
        arguments: [true, false]
    )
    func pressSinceStands(byKey: Bool) throws {
        let (core, box) = try makeCore()
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        report(in: core, box)
        box.now += 0.01
        if byKey {
            pressKey(core, box)
        } else {
            core.stampLeftClick(at: .zero)
        }
        box.now += 0.02
        close(in: core)
        expectFollowed(core, box)
        box.now += 0.12
        report(in: core, box)
        expectFollowed(core, box)
    }

    /// Both reports undone: the second found the first one's trackers.
    @Test("Two reports ahead of the close are both undone")
    func earlyDuplicateIsUndone() throws {
        let (core, box) = try makeCore()
        add(WindowID(7), pid: Fallback.finder.pid, to: 3, in: core)
        core.state.workspaces.focus(WindowID(7), in: SpaceID(3))
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        report(in: core, box)
        box.now += 0.05
        report(in: core, box)
        box.now += 0.01
        close(in: core)
        expectStayed(core, box)
        #expect(core.state.workspaces[SpaceID(3)]?.focused == WindowID(7))
    }

    @Test("Two windows of one hidden Space are both undone")
    func earlyPairIsUndone() throws {
        let (core, box) = try makeCore()
        for id in [WindowID(6), WindowID(7)] {
            add(id, pid: Fallback.finder.pid, to: 3, in: core)
        }
        core.state.workspaces.focus(WindowID(7), in: SpaceID(3))
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        report(in: core, box)
        report(WindowID(6), in: core, box)
        box.now += 0.01
        close(in: core)
        expectStayed(core, box)
        #expect(core.state.workspaces[SpaceID(3)]?.focused == WindowID(7))
        #expect(core.state.workspaces.focusReturnCandidate == WindowID(7))
    }

    @Test("Two windows of two hidden Spaces leave the second's focus")
    func earlyPairAcrossSpaces() throws {
        let (core, box) = try makeCore()
        for id in [WindowID(6), WindowID(7)] {
            add(id, pid: 900_006, to: 4, in: core)
        }
        core.state.workspaces.focus(WindowID(7), in: SpaceID(4))
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        report(in: core, box)
        report(WindowID(6), in: core, box)
        box.now += 0.01
        close(in: core)
        expectStayed(core, box)
        #expect(core.state.workspaces[SpaceID(4)]?.focused == WindowID(7))
    }

    /// A focus of KiwiDesk's between the two makes the second report
    /// a new one, however old the first.
    @Test("A later quit falling back to the same window is taken back")
    func laterQuitIsItsOwn() throws {
        let (core, box) = try makeCore()
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        report(in: core, box)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        box.now += 1
        report(in: core, box)
        box.now += 0.02
        close(in: core)
        expectStayed(core, box)
    }

    /// The first report's age decides, or a duplicate would make the
    /// user's switch off a slow quit look like macOS's pick.
    @Test("A duplicate makes the switch no younger")
    func duplicateKeepsTheAge() throws {
        let (core, box) = try makeCore()
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        report(in: core, box)
        box.now += 0.14
        report(in: core, box)
        box.now += 0.05
        close(in: core)
        expectFollowed(core, box)
    }

    /// The first window's close-return focuses the second, which
    /// retires the newer key while the follow is still pending.
    @Test("A quit with two windows here is taken back at the last")
    func twoWindowQuit() throws {
        let (core, box) = try makeCore()
        add(WindowID(9), pid: Self.closer, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        report(in: core, box)
        box.now += 0.03
        close(in: core)
        try #require(core.newerKey == nil)
        try #require(core.focusedWindowID == WindowID(9))
        box.now += 0.01
        close(WindowID(9), in: core)
        expectStayed(core, box)
    }

    /// The same two closes by an app that runs on: the switch off it
    /// stands, and its duplicate report is honored.
    @Test("A left app closing two windows arms nothing")
    func leftTwoWindowAppArmsNothing() throws {
        let (core, box) = try makeCore()
        add(WindowID(9), pid: Self.closer, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        report(in: core, box)
        box.now += 0.03
        close(in: core)
        try #require(core.newerKey == nil)
        box.now += 0.03
        close(WindowID(9), in: core)
        #expect(core.desktopYield.emptied == nil)
        box.now += 0.09
        report(in: core, box)
        expectFollowed(core, box)
    }

    /// The press `pressSinceStands` injects reaches the live tap only
    /// through an open gate.
    @Test("An honored hidden report opens the key stamp gate")
    func earlyReportOpensTheGate() throws {
        let (core, box) = try makeCore()
        core.keyStampGate.schedule = { _, _ in }
        core.tiler.placements.forgetAll()
        core.keys.setKeyStampGate(open: false)
        report(in: core, box)
        #expect(core.keys.keyPressStamp.gateOpen)
        core.keyStampLapseCheck()
        #expect(core.keys.keyPressStamp.gateOpen)
        box.now += KiwiCore.selfRaiseEchoWindow
        core.keyStampLapseCheck()
        #expect(!core.keys.keyPressStamp.gateOpen)
    }

    @Test("A report too old to be this close's stands")
    func oldReportStands() throws {
        let (core, box) = try makeCore()
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        report(in: core, box)
        box.now += KiwiCore.emptiedSpaceLead + 0.01
        close(in: core)
        expectFollowed(core, box)
    }

    @Test("A shown window ahead of the close keeps the key")
    func earlyShownWindowStands() throws {
        let (core, box) = try makeCore(split: true)
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        report(in: core, box)
        box.now += 0.03
        close(in: core)
        expectFollowed(core, box)
    }

    /// The exit folds the windows away with no removal of their own.
    @Test("An exit seen first owes the same", arguments: [true, false])
    func exitFirst(reportFirst: Bool) throws {
        let (core, box) = try makeCore()
        core.eventLoop.processIdentity.runs = { $0 != Self.closer }
        if reportFirst { report(in: core, box) }
        box.now += 0.03
        core.handle(.appTerminated(pid: Self.closer))
        if !reportFirst { report(in: core, box) }
        expectStayed(core, box)
    }

    @Test("Another app's exit arms nothing")
    func otherExitArmsNothing() throws {
        let (core, _) = try makeCore()
        close(in: core)
        core.desktopYield.emptied = nil
        core.handle(.appTerminated(pid: Fallback.finder.pid))
        #expect(core.desktopYield.emptied == nil)
    }

    @Test("A tab re-key keeps the hidden window known")
    func rekeyIsKnown() throws {
        let (core, box) = try makeCore()
        close(in: core)
        core.handle(.windowRekeyed(Self.hidden, WindowID(30)))
        report(WindowID(30), in: core, box)
        expectStayed(core, box)
    }
}
