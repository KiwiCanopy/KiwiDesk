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
