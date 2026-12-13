import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The plate motion's records (#3808): a change between live,
/// parked and open is held on the window's last frame and filed as
/// a play, a forced pass holds and plays nothing, and every
/// per-window record is forgotten, rekeyed and swept as one. Pure
/// engine calls with `plays` set by hand, since every test core
/// keeps it off.
@Suite("Plate ledger (#3808)")
@MainActor
struct PlateLedgerTests {
    private let w1 = WindowID(1)
    private let w2 = WindowID(2)
    private let cell = CGRect(x: 600, y: 0, width: 300, height: 800)
    private let park = CGRect(x: 1700, y: 1000, width: 500, height: 800)
    private let open = CGRect(x: 400, y: 0, width: 500, height: 800)

    /// An engine whose ledger plays, with `w1` parked under its
    /// plate at `park` by an earlier pass.
    private func parkedEngine() -> TilingEngine {
        let engine = TilingEngine()
        engine.plateLedger.plays = true
        engine.plateLedger.states[w1] = .parked
        engine.plateLedger.issued[w1] = park
        return engine
    }

    @Test("A parked window that opens is held at its park and plays")
    func openingIsHeld() {
        let engine = parkedEngine()
        let frames = engine.holdingPlateMotion(
            [w1: open],
            plates: [w1: cell],
            windows: [w1],
            focused: w1
        )
        #expect(frames[w1] == park)
        #expect(engine.isPlateHeld(w1))
        let motions = engine.takePlateMotions()
        #expect(motions.map(\.kind) == [.open])
        #expect(motions.first?.from == cell)
        #expect(motions.first?.to == open)
        // The release lets the decided frame through.
        engine.releasePlateHold(w1)
        let next = engine.holdingPlateMotion(
            [w1: open],
            plates: [w1: cell],
            windows: [w1],
            focused: w1
        )
        #expect(next[w1] == open)
        #expect(engine.takePlateMotions().isEmpty)
    }

    @Test("A live window that plates is covered before it parks")
    func parkingIsCovered() {
        let engine = TilingEngine()
        engine.plateLedger.plays = true
        engine.plateLedger.issued[w1] = cell
        let frames = engine.holdingPlateMotion(
            [w1: park],
            plates: [w1: cell],
            windows: [w1],
            focused: nil
        )
        #expect(frames[w1] == cell)
        #expect(engine.takePlateMotions().map(\.kind) == [.cover])
    }

    @Test("A forced pass holds nothing and plays nothing")
    func forcedPassWritesOnce() {
        let engine = parkedEngine()
        engine.plateLedger.holds[w1] = park
        engine.probeBeyondBoundsPass = true
        let frames = engine.holdingPlateMotion(
            [w1: cell],
            plates: [:],
            windows: [w1],
            focused: nil
        )
        #expect(frames[w1] == cell)
        #expect(!engine.isPlateHeld(w1))
        #expect(engine.takePlateMotions().isEmpty)
        #expect(engine.plateLedger.states[w1] == nil)
    }

    @Test("Without plays a change lands in one write")
    func noPlaysNoHold() {
        let engine = parkedEngine()
        engine.plateLedger.plays = false
        let frames = engine.holdingPlateMotion(
            [w1: open],
            plates: [w1: cell],
            windows: [w1],
            focused: w1
        )
        #expect(frames[w1] == open)
        #expect(!engine.isPlateHeld(w1))
    }

    /// Every per-window dictionary of the ledger, by reflection.
    private func records(
        _ ledger: TilingEngine.PlateLedger
    ) -> [String: Set<WindowID>] {
        var out: [String: Set<WindowID>] = [:]
        for child in Mirror(reflecting: ledger).children {
            guard let label = child.label,
                let map = child.value as? [WindowID: Any]
            else { continue }
            out[label] = Set(map.keys)
        }
        return out
    }

    /// A ledger with `w1` in every per-window record; reds when a
    /// new record is not filled here.
    private func filledEngine() -> TilingEngine {
        let engine = parkedEngine()
        engine.plateLedger.holds[w1] = park
        engine.plateLedger.covering[w1] = park
        engine.plateLedger.cells[w1] = cell
        engine.plateLedger.openAt[w1] = cell
        engine.plateLedger.closes[w1] = PlateCloseMark(
            at: Date(timeIntervalSince1970: 0),
            focus: nil
        )
        let filled = records(engine.plateLedger)
        let onlyW1 = filled.values.allSatisfy { $0 == [w1] }
        #expect(filled.count >= 3)
        #expect(onlyW1, "\(filled)")
        return engine
    }

    @Test("Forget clears every per-window record")
    func forgetReachesEveryRecord() {
        let engine = filledEngine()
        engine.forgetPlate(w1)
        let empty = records(engine.plateLedger).values.allSatisfy(\.isEmpty)
        #expect(empty)
    }

    @Test("Rekey moves every per-window record")
    func rekeyReachesEveryRecord() {
        let engine = filledEngine()
        engine.rekeyPlate(w1, to: w2)
        let moved = records(engine.plateLedger).values
            .allSatisfy { $0 == [w2] }
        #expect(moved)
    }

    @Test("The sweep drops a window that left the plating layouts")
    func sweepReachesEveryRecord() {
        let engine = filledEngine()
        engine.sweepPlates(keeping: [w2])
        let swept = records(engine.plateLedger).values
            .allSatisfy(\.isEmpty)
        #expect(swept)
        let kept = filledEngine()
        kept.sweepPlates(keeping: [w1])
        let held = records(kept.plateLedger).values
            .allSatisfy { $0 == [w1] }
        #expect(held)
    }

    @Test(
        "A window out of every plating pass comes back live",
        .enabled(if: NSScreen.main != nil)
    )
    func leavingTheLayoutForgets() {
        let core = makeTestCore()
        core.tiler.plateLedger.states[w1] = .parked
        core.tiler.plateLedger.issued[w1] = park
        // A recording pass that lays `w1` out nowhere sweeps it.
        core.tiler.retile(state: core.state)
        #expect(core.tiler.plateLedger.states[w1] == nil)
        #expect(core.tiler.plateLedger.issued[w1] == nil)
    }
}
