import Foundation
import Testing

@testable import KiwiDeskCore

/// The switch settle, a sticky visitor, and how long a lent app and an
/// activation of ours count (#3847).
extension RaiseHandBackTests {
    /// A tiled restore with a sticky visitor taken while it runs: the
    /// live anchor, so no newer key, with the tile still in the slot.
    private func visited() throws -> Rig {
        let rig = try start(.tiles)
        Desk().add(12, floating: true, sticky: .global, to: 3, in: rig.core)
        rig.own(WindowID(12), by: Self.floatApp)
        rig.front = Self.floatApp
        rig.core.handle(.windowFocused(WindowID(12)))
        try #require(rig.core.focusedWindowID == WindowID(12))
        try #require(rig.core.activeSpace?.focused == Desk.tile)
        return rig
    }

    /// The restore lifted tiles over the other floats, so the visitor
    /// owes them the raise a focused float does.
    @Test("A sticky visitor taken during a restore keeps the focus")
    func visitorYields() async throws {
        let rig = try visited()
        try await rig.finish()
        #expect(!rig.handedBack.contains(Desk.tile))
        #expect(rig.handedBack.contains(WindowID(12)))
        #expect(rig.server.raised.contains(Desk.laneFloat))
    }

    @Test("Standing down leaves the visitor's own float raise")
    func visitorKeepsItsDebt() async throws {
        let rig = try visited()
        rig.core.floatRaiseDebt.owed = WindowID(12)
        rig.core.deferred.schedule(.floatRaise, after: .seconds(60)) {}
        #expect(!rig.core.raiseHandsBack(to: Desk.tile))
        #expect(rig.core.floatRaiseDebt.owed == WindowID(12))
        #expect(rig.core.deferred.task(for: .floatRaise)?.isCancelled == false)
        rig.core.deferred.cancel(.floatRaise)
        try await rig.finish()
    }

    @Test("An app raised long ago counts as a switch again")
    func lentAppAges() async throws {
        let rig = try start(.floats)
        try await rig.finish()
        try #require(rig.server.raised == [Desk.laneFloat])
        let later = Date().addingTimeInterval(60)
        rig.core.wallClock = { later }
        rig.core.selfRaiseStamps = [:]
        begin(.floats, rig)
        rig.front = Self.floatApp
        try await rig.finish()
        try #require(rig.server.raised == [Desk.laneFloat])
        #expect(rig.handedBack.isEmpty)
    }

    /// Sequences that keep overlapping hand nothing back in between, so
    /// an app the first one raised can hold the front past the window.
    @Test("A lent app does not age while a sequence runs")
    func lentAppOutlastsAnOverlap() async throws {
        let rig = try start(.floats)
        rig.core.raiseHandBack.lent[Self.otherApp] = .distantPast
        // Another anchor's baseline: the same one's returns early.
        rig.core.raiseHandBack.baseline = nil
        rig.core.noteRaiseBaseline()
        #expect(rig.core.raiseHandBack.lent[Self.otherApp] != nil)
        try await rig.finish()
        rig.core.noteRaiseBaseline()
        #expect(rig.core.raiseHandBack.lent[Self.otherApp] == nil)
    }

    /// Jump raises a full-screen window itself, so it stamps it too.
    @Test("An asked-for app keeps the front past its own raise stamp")
    func askedForAppOutranksItsStamp() async throws {
        let rig = try start(.floats)
        rig.core.stampSelfRaise(Desk.laneTile, now: rig.core.wallClock())
        rig.core.noteOwnActivation(Self.laneApp)
        rig.front = Self.laneApp
        try await rig.finish()
        #expect(!rig.handedBack.contains(Desk.tile))
    }

    /// No follow ends it: the raise was running as that fired.
    @Test("A stand-down ends a newer key whose app was left")
    func standDownEndsALeftKey() async throws {
        let rig = try start(.floats)
        rig.core.handle(.windowFocused(Desk.laneTile))
        try #require(rig.core.newerKey == Desk.laneTile)
        rig.core.deferred.cancel(.focusFollow)
        rig.front = Self.otherApp
        try await rig.finish()
        #expect(rig.handedBack.isEmpty)
        #expect(rig.core.raiseHandBack.newerKey == nil)
    }

    @Test("A reopened app is recorded as our own activation")
    func reopenIsRecorded() throws {
        let rig = Rig(try Desk().makeCore(stacking: [3, 30, 1]))
        rig.core.openOrFocus.runningAppPID = { _ in Self.otherApp }
        rig.core.openOrFocus.openApp = { _, _ in false }
        #expect(!rig.core.reopenApp("app"))
        #expect(rig.core.raiseHandBack.activation == nil)
        rig.core.openOrFocus.openApp = { _, _ in true }
        #expect(rig.core.reopenApp("app"))
        #expect(rig.core.raiseHandBack.activation?.pid == Self.otherApp)
    }

    /// A switch's settle reads the app it left still in front, which
    /// is also what ⌘Tab back to that app looks like (#463).
    @Test("A switch's settle leaves a newer key alone")
    func switchSettleStandsDown() async throws {
        let rig = try start(.floats)
        try await rig.finish()
        rig.core.selfRaiseStamps = [:]
        rig.front = Self.laneApp
        rig.core.reassertSwitchFocus(
            priorFrontmost: Self.laneApp,
            since: rig.core.wallClock(),
            context: "test"
        )
        try #require(rig.handedBack == [Desk.tile])
        rig.core.selfRaiseStamps = [:]
        rig.core.handle(.windowFocused(Desk.laneTile))
        rig.core.reassertSwitchFocus(
            priorFrontmost: Self.laneApp,
            since: rig.core.wallClock(),
            context: "test"
        )
        #expect(rig.handedBack.isEmpty)
        rig.core.deferred.cancel(.floatRaise)
        rig.core.deferred.cancel(.focusFollow)
    }
}
