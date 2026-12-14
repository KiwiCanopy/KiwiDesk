import Foundation
import Testing

@testable import KiwiDeskCore

/// A switch made after the anchor took the focus and before its
/// sequence began, to an app that has not reported its window
/// (#3859 ▸ Ruling): a press after the focus makes it the user's.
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
        rig.core.wallClock = { Self.focusAt }
        rig.core.raiseHandBack.anchorFocus = nil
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

    /// When the anchor takes the focus in these rigs.
    static let focusAt = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// The user brings `pid` forward with a click, or a key press,
    /// `after` seconds past the focus; the activation lands `lag`
    /// seconds after the press, through the activation door.
    private func press(
        _ pid: pid_t,
        after: TimeInterval = 0.05,
        byKey: Bool = false,
        lag: TimeInterval = 0.05,
        _ rig: Rig
    ) {
        let moment = Self.focusAt.addingTimeInterval(after)
        let activated = moment.addingTimeInterval(lag)
        if byKey {
            rig.core.pressedActivation.lastKeyPress = {
                .init(at: moment.timeIntervalSinceReferenceDate, age: lag)
            }
        } else {
            rig.core.pressedActivation.notePress(at: moment, absorbed: false)
        }
        rig.core.wallClock = { activated }
        rig.core.noteAppActivation(
            .init(pid: pid, bundleID: nil, launchedAt: nil),
            now: activated
        )
    }

    @Test(
        "An app pressed to before the sequence began keeps the front",
        arguments: Door.allCases,
        Closer.allCases
    )
    func earlySwitchStands(door: Door, closer: Closer) async throws {
        let rig = try await focused(door, closer: closer)
        press(Self.otherApp, rig)
        rig.front = Self.otherApp
        begin(closer, rig)
        try await rig.finish()
        #expect(rig.core.raiseHandBack.baseline?.front == Self.otherApp)
        #expect(rig.handedBack.isEmpty)
    }

    @Test("A key press counts as a click does")
    func keyPressStands() async throws {
        let rig = try await focused(.command)
        press(Self.otherApp, byKey: true, rig)
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack.isEmpty)
    }

    /// An app that takes the front by itself, or macOS's pick after
    /// an app's last window goes.
    @Test("An app in front with no press is no switch")
    func unpressedSwitchIsNoSwitch() async throws {
        let rig = try await focused(.command)
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }

    /// The shortcut that moved the focus stamps its press first.
    @Test("A press before the focus never counts")
    func pressBeforeFocusIsNoSwitch() async throws {
        let rig = try await focused(.command)
        press(Self.otherApp, after: -0.05, byKey: true, rig)
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }

    @Test("A key press older than its grace binds no activation")
    func oldKeyPressIsNoSwitch() async throws {
        let rig = try await focused(.command)
        press(
            Self.otherApp,
            byKey: true,
            lag: PressedActivation.keyGrace + 0.05,
            rig
        )
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }

    @Test("A press that brought another app forward is no switch")
    func pressForAnotherAppIsNoSwitch() async throws {
        let rig = try await focused(.command)
        press(Self.laneApp, rig)
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }

    /// The report of a commanded focus can land after the switch.
    @Test("A late report keeps the command's moment")
    func lateReportKeepsTheMoment() async throws {
        let rig = try await focused(.command)
        press(Self.otherApp, rig)
        rig.front = Self.otherApp
        focusAnchor(.report, rig)
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack.isEmpty)
    }

    /// A press before the repeat is older than the focus it judges.
    @Test("A repeated command restarts the moment")
    func repeatedCommandRestarts() async throws {
        let rig = try await focused(.command)
        press(Self.otherApp, rig)
        rig.front = Self.otherApp
        focusAnchor(.command, rig)
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }

    @Test("A moment past the echo window decides nothing")
    func oldMomentExpires() async throws {
        let rig = try await focused(.command)
        press(Self.otherApp, rig)
        rig.front = Self.otherApp
        let later = Self.focusAt.addingTimeInterval(
            KiwiCore.selfRaiseEchoWindow + 0.1
        )
        rig.core.wallClock = { later }
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }

    @Test("Another window's moment decides nothing")
    func otherAnchorsMomentIsIgnored() async throws {
        let rig = try await focused(.command)
        rig.core.raiseHandBack.anchorFocus?.anchor = Desk.laneTile
        press(Self.otherApp, rig)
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

    /// A press can bind to an activation of KiwiDesk's own for an
    /// earlier focus, landing after it.
    @Test("A press bound to our own landing is no switch")
    func pressOnOwnLandingIsNoSwitch() async throws {
        let rig = try await focused(.command)
        press(Self.otherApp, rig)
        rig.core.raiseHandBack.activation = .init(
            pid: Self.otherApp,
            anchor: Desk.laneTile,
            at: rig.core.wallClock()
        )
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack.contains(Desk.tile))
    }

    /// An activation of ours long past cannot claim a pressed switch.
    @Test("An activation past its echo window is no landing of ours")
    func oldActivationIsASwitch() async throws {
        let rig = try await focused(.command)
        rig.core.raiseHandBack.activation = .init(
            pid: Self.otherApp,
            anchor: Desk.laneTile,
            at: Self.focusAt.addingTimeInterval(
                -1.2 * KiwiCore.selfRaiseEchoWindow
            )
        )
        press(Self.otherApp, rig)
        rig.front = Self.otherApp
        begin(.floats, rig)
        try await rig.finish()
        #expect(rig.handedBack.isEmpty)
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
        records.anchorFocus = .init(anchor: old, at: .now)
        records.rekey(old: old, new: new)
        #expect(records.newerKey?.window == new)
        #expect(records.activation?.anchor == new)
        #expect(records.outrun?.anchor == new)
        #expect(records.baseline?.anchor == new)
        #expect(records.anchorFocus?.anchor == new)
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
        #expect(rig.core.raiseHandBack.anchorFocus?.anchor == fresh)
    }

    private static func windowIDs(in value: Any) -> [WindowID] {
        if let id = value as? WindowID { return [id] }
        return Mirror(reflecting: value).children.flatMap {
            windowIDs(in: $0.value)
        }
    }
}
