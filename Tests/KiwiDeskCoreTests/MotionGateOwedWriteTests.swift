import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The motion gate's owed direct writes (#2627, #2628): a write is
/// owed only while the gate holds and holds a pass of its own; the
/// payer tries a window's writes in precedence order, falling
/// through to the next where one writes nothing, inside a scope
/// where nothing holds. The gate stands alone, its hand and clock
/// driven by hand.
@Suite("Motion gate owed writes")
@MainActor
struct MotionGateOwedWriteTests {
    private let window = WindowID(4)

    private func gate(moving: Bool) -> MotionGate {
        let gate = MotionGate()
        gate.clock = { 100 }
        gate.schedule = { _, _ in }
        gate.onLog = { _ in }
        gate.quiescence.sinceMouseMoved = { moving ? 0.05 : 10 }
        return gate
    }

    @Test("a write is owed only while the gate holds")
    func owesOnlyWhileHolding() {
        let resting = gate(moving: false)
        #expect(!resting.owe(.reanchor, for: window))
        #expect(resting.owedWrites.isEmpty)
        let moving = gate(moving: true)
        #expect(moving.owe(.reanchor, for: window))
        #expect(moving.owedWrites[window] == [.reanchor])
    }

    @Test("a write owed while nothing is owed holds a pass")
    func oweAloneHoldsAPass() {
        let gate = gate(moving: true)
        #expect(gate.owed == nil)
        _ = gate.owe(.reanchor, for: window)
        #expect(gate.owed != nil)
    }

    @Test("a placement paid ahead of a re-anchor drops the re-anchor")
    func placementPaysFirst() {
        let gate = gate(moving: true)
        _ = gate.owe(.reanchor, for: window)
        _ = gate.owe(.floatPlacement, for: window)
        var paid: [MotionGate.OwedWrite] = []
        gate.payWrites { _, write in
            paid.append(write)
            return true
        }
        #expect(paid == [.floatPlacement])
        #expect(gate.owedWrites.isEmpty)
    }

    @Test("a placement no longer due falls through to the re-anchor")
    func placementFallsThrough() {
        let gate = gate(moving: true)
        _ = gate.owe(.floatPlacement, for: window)
        _ = gate.owe(.reanchor, for: window)
        var paid: [MotionGate.OwedWrite] = []
        gate.payWrites { _, write in
            paid.append(write)
            return write == .reanchor
        }
        #expect(paid == [.floatPlacement, .reanchor])
    }

    /// The replay's frame is a capture from before the rest: a
    /// write derived from the state as it now is outranks it.
    @Test("a restore ranks last")
    func restoreRanksLast() {
        #expect(
            MotionGate.OwedWrite.allCases.last == .restore
        )
        let gate = gate(moving: true)
        _ = gate.owe(.restore, for: window)
        _ = gate.owe(.reanchor, for: window)
        var paid: [MotionGate.OwedWrite] = []
        gate.payWrites { _, write in
            paid.append(write)
            return true
        }
        #expect(paid == [.reanchor])
    }

    @Test("forgetting one kind keeps the others owed")
    func forgetOneKind() {
        let gate = gate(moving: true)
        let other = WindowID(5)
        _ = gate.owe(.restore, for: window)
        _ = gate.owe(.reanchor, for: window)
        _ = gate.owe(.restore, for: other)
        gate.forgetWrites(.restore)
        #expect(gate.owedWrites == [window: [.reanchor]])
    }

    /// A payment re-enters its writer, which asks the gate again:
    /// inside the payment nothing holds, so it writes.
    @Test("nothing holds while the writes are paid")
    func paymentHoldsNothing() {
        let gate = gate(moving: true)
        _ = gate.owe(.reanchor, for: window)
        var heldInside = true
        gate.payWrites { _, _ in
            heldInside = gate.holdsNow
            return true
        }
        #expect(!heldInside)
        #expect(gate.holdsNow)
    }

    /// A cell plate's landing (#3808) runs while the hand moves,
    /// as a switch does, yet reads as no switch, so its instant
    /// asks still owe the #677 settle probe.
    @Test("a watched play admits but is no switch")
    func watchedPlayIsNoSwitch() {
        let gate = gate(moving: true)
        let pass = MotionGate.Owed(
            animated: nil,
            pass: .event,
            newlyCreatedWindow: nil,
            sizing: .mayInstantSize
        )
        var admitted: MotionGate.Owed?
        var switching = true
        gate.exemptingWatchedPlay {
            admitted = gate.admit(pass)
            switching = gate.isSwitching
        }
        #expect(admitted == pass)
        #expect(!switching)
        #expect(gate.admit(pass) == nil)
    }
}
