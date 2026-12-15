import Foundation
import Testing

@testable import KiwiDeskCore

/// How long the anchor's moment decides (#3859): from the focus to
/// the start of its sequence, however long the raises then take, and
/// never restarted by the sequence's own re-assert.
extension RaiseHandBackTests {
    @Test("A sequence that outlasts the moment keeps the press")
    func longSequenceKeepsThePress() async throws {
        let rig = try await focused(.command)
        press(Self.otherApp, rig)
        rig.front = Self.otherApp
        begin(.floats, rig)
        rig.core.wallClock = {
            Self.focusAt.addingTimeInterval(
                KiwiCore.selfRaiseEchoWindow + 0.5
            )
        }
        try await rig.finish()
        #expect(rig.handedBack.isEmpty)
    }

    @Test("A closing re-assert keeps the anchor's moment")
    func reassertKeepsTheMoment() async throws {
        let rig = try await focused(.command)
        let later = Self.focusAt.addingTimeInterval(0.3)
        rig.core.wallClock = { later }
        rig.core.focusWindow(Desk.tile, warp: false, reasserting: true)
        #expect(rig.core.raiseHandBack.anchorFocus?.at == Self.focusAt)
        rig.core.focusWindow(Desk.tile, warp: false)
        #expect(rig.core.raiseHandBack.anchorFocus?.at == later)
    }

    /// A clicked tile in a layout that places nothing: no ledger
    /// entry opens the gate, so the moment must.
    @Test("The report door opens the key stamp gate")
    func reportOpensTheGate() async throws {
        let rig = try start(.floats)
        try await rig.finish()
        rig.core.wallClock = { Self.focusAt }
        rig.core.raiseHandBack.anchorFocus = nil
        rig.core.keys.setKeyStampGate(open: false)
        focusAnchor(.report, rig)
        #expect(rig.core.keys.keyPressStamp.gateOpen)
    }
}

extension RaiseHandBackTests {
    /// A sequence begun under one anchor and closed on another: the
    /// press read at the start belongs to the first.
    @Test("A press read for another anchor decides nothing")
    func startPressForAnotherAnchor() async throws {
        let rig = try await focused(.command)
        press(Self.otherApp, rig)
        rig.front = Self.otherApp
        begin(.floats, rig)
        rig.core.raiseHandBack.baseline?.anchor = Desk.laneTile
        try await rig.finish()
        #expect(rig.handedBack == [Desk.tile])
    }
}
