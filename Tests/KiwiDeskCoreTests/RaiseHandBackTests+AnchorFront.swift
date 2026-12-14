import Foundation
import Testing

@testable import KiwiDeskCore

/// A switch made after the anchor took the focus and before its
/// sequence began, to an app that has not reported its window (#3847).
extension RaiseHandBackTests {
    enum Door: CaseIterable { case command, report }

    /// A rig at rest whose anchor just took the focus through `door`,
    /// its own follow-up raise dropped.
    private func focused(
        _ door: Door,
        closer: Closer = .floats
    ) async throws -> Rig {
        let rig = try start(closer)
        try await rig.finish()
        rig.core.raiseHandBack.anchorFront = nil
        focusAnchor(door, rig)
        return rig
    }

    private func focusAnchor(_ door: Door, _ rig: Rig) {
        switch door {
        case .command:
            rig.core.focusWindow(Desk.tile, warp: false)
        case .report:
            rig.core.selfRaiseStamps = [:]
            rig.core.handle(.windowFocused(Desk.tile))
        }
        rig.core.deferred.cancel(.floatRaise)
        rig.core.floatRaiseDebt.owed = nil
        rig.core.selfRaiseStamps = [:]
    }

    @Test(
        "An app taken before the sequence began keeps the front",
        arguments: Door.allCases,
        Closer.allCases
    )
    func earlySwitchStands(door: Door, closer: Closer) async throws {
        let rig = try await focused(door, closer: closer)
        rig.front = Self.otherApp
        begin(closer, rig)
        try await rig.finish()
        #expect(rig.core.raiseHandBack.baseline?.front == Self.otherApp)
        #expect(rig.handedBack.isEmpty)
    }

    /// The report of a commanded focus can land after the switch.
    @Test("A late report keeps the command's reading")
    func lateReportKeepsTheReading() async throws {
        let rig = try await focused(.command)
        rig.front = Self.otherApp
        focusAnchor(.report, rig)
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack.isEmpty)
    }

    /// The app in front is the one the command left, still landing.
    @Test("A repeated command takes the front from the app it left")
    func repeatedCommandReadsAgain() async throws {
        let rig = try await focused(.command)
        rig.front = Self.otherApp
        focusAnchor(.command, rig)
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }

    @Test("A reading past the echo window decides nothing")
    func oldReadingExpires() async throws {
        let rig = try await focused(.command)
        rig.front = Self.otherApp
        let later = Date().addingTimeInterval(60)
        rig.core.wallClock = { later }
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }

    @Test("Another window's reading decides nothing")
    func otherAnchorsReadingIsIgnored() async throws {
        let rig = try await focused(.command)
        let noted = try #require(rig.core.raiseHandBack.anchorFront)
        rig.core.raiseHandBack.anchorFront = .init(
            anchor: Desk.laneTile,
            front: noted.front,
            at: noted.at
        )
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }

    /// Back to the app the focus came from: only the sequence's start
    /// saw another one in front.
    @Test("A switch back to the app the focus left keeps the front")
    func switchBackStands() async throws {
        let rig = try await focused(.command)
        rig.own(Desk.laneTile, by: Self.otherApp)
        rig.front = Self.otherApp
        focusAnchor(.command, rig)
        rig.front = Self.anchorApp
        begin(.floats, rig)
        rig.front = Self.otherApp
        try await rig.finish()
        #expect(rig.handedBack.isEmpty)
    }

    /// The window focused before the anchor lands late, past its own
    /// stamp and inside the anchor's reading.
    @Test("A late landing of an earlier focus is no switch")
    func lateLandingIsNoSwitch() async throws {
        let rig = try await focused(.command)
        let start = Date()
        let window = KiwiCore.selfRaiseEchoWindow
        rig.core.selfRaiseStamps = [
            Desk.laneTile: start.addingTimeInterval(-0.6 * window)
        ]
        rig.core.wallClock = { start }
        rig.core.noteCommandedFocus(Desk.tile, leaving: nil)
        rig.core.wallClock = { start.addingTimeInterval(0.6 * window) }
        rig.front = Self.laneApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack.contains(Desk.tile))
    }

    @Test("A late landing of an app brought forward is no switch")
    func lateActivationIsNoSwitch() async throws {
        let rig = try await focused(.command)
        let start = Date()
        let window = KiwiCore.selfRaiseEchoWindow
        rig.core.raiseHandBack.activation = .init(
            pid: Self.otherApp,
            anchor: Desk.laneTile,
            at: start.addingTimeInterval(-0.6 * window)
        )
        rig.core.wallClock = { start }
        rig.core.noteCommandedFocus(Desk.tile, leaving: nil)
        rig.core.wallClock = { start.addingTimeInterval(0.6 * window) }
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack.contains(Desk.tile))
    }

    /// A desktop hand-over's replaced activation can land late too.
    @Test("A late landing of an outrun activation is no switch")
    func lateOutrunIsNoSwitch() async throws {
        let rig = try await focused(.command)
        let start = Date()
        let window = KiwiCore.selfRaiseEchoWindow
        rig.core.raiseHandBack.activation = nil
        rig.core.raiseHandBack.outrun = .init(
            pid: Self.otherApp,
            anchor: Desk.laneTile,
            at: start.addingTimeInterval(-0.6 * window)
        )
        rig.core.wallClock = { start }
        rig.core.noteCommandedFocus(Desk.tile, leaving: nil)
        rig.core.wallClock = { start.addingTimeInterval(0.6 * window) }
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack.contains(Desk.tile))
    }

    @Test("An activation past its echo window is no landing of ours")
    func oldActivationIsASwitch() async throws {
        let rig = try await focused(.command)
        let start = Date()
        let window = KiwiCore.selfRaiseEchoWindow
        rig.core.raiseHandBack.activation = .init(
            pid: Self.otherApp,
            anchor: Desk.laneTile,
            at: start.addingTimeInterval(-1.2 * window)
        )
        rig.core.wallClock = { start }
        rig.core.noteCommandedFocus(Desk.tile, leaving: nil)
        rig.core.wallClock = { start.addingTimeInterval(0.2 * window) }
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack.isEmpty)
    }

    /// An app that quits hands the front to one macOS picks.
    @Test("The app macOS picks after a quit is no switch")
    func successorOfAGoneAppIsNoSwitch() async throws {
        let rig = try await focused(.command)
        rig.front = 4_000_005
        focusAnchor(.command, rig)
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }

    @Test("A re-key moves every window the records name")
    func rekeyFollows() {
        let old = WindowID(1)
        let new = WindowID(2)
        let records = RaiseHandBack()
        records.newerKey = .init(window: old, keyWrites: 0)
        records.activation = .init(pid: 1, anchor: old, at: .now)
        records.outrun = .init(pid: 1, anchor: old, at: .now)
        records.baseline = .init(anchor: old, front: nil)
        records.anchorFront = .init(
            anchor: old,
            front: nil,
            at: .now
        )
        records.rekey(old: old, new: new)
        #expect(records.newerKey?.window == new)
        #expect(records.activation?.anchor == new)
        #expect(records.outrun?.anchor == new)
        #expect(records.baseline?.anchor == new)
        #expect(records.anchorFront?.anchor == new)
        // A record added later reds here until the fixture fills it
        // and the re-key moves it.
        for child in Mirror(reflecting: records).children {
            let value = Mirror(reflecting: child.value)
            if value.displayStyle == .optional {
                #expect(!value.children.isEmpty, "\(child.label ?? "")")
            }
        }
        #expect(!Self.windowIDs(in: records).contains(old))
    }

    @Test("A native-tab re-key moves the core's records")
    func rekeyEventMovesTheRecords() async throws {
        let rig = try await focused(.command)
        let fresh = WindowID(4_000_077)
        rig.core.handleWindowRekeyed(old: Desk.tile, new: fresh)
        #expect(rig.core.raiseHandBack.anchorFront?.anchor == fresh)
    }

    private static func windowIDs(in value: Any) -> [WindowID] {
        if let id = value as? WindowID { return [id] }
        return Mirror(reflecting: value).children.flatMap {
            windowIDs(in: $0.value)
        }
    }
}
