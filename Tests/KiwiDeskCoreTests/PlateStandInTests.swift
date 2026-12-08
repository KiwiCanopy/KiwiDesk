import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Where a plated window's overlays stand (#3814): the cell while
/// the plate is shut, the window while it is open, the plate's
/// start while an opening's hold keeps the window parked, and the
/// window while a cover's hold keeps it shown.
@Suite("Plate stand-in (#3814)")
@MainActor
struct PlateStandInTests {
    private let w1 = WindowID(1)
    private let space = SpaceID(1)
    private let cell = CGRect(x: 600, y: 0, width: 300, height: 800)
    private let park = CGRect(x: 1700, y: 1000, width: 500, height: 800)
    private let open = CGRect(x: 400, y: 0, width: 500, height: 800)

    private func engine(_ state: TilingEngine.PlateState) -> TilingEngine {
        let engine = TilingEngine()
        engine.plateLedger.plays = true
        engine.plateLedger.states[w1] = state
        engine.plateLedger.issued[w1] = state == .parked ? park : cell
        if state != .live { engine.plateLedger.cells[w1] = cell }
        engine.cellPlates[space] = [w1: cell]
        return engine
    }

    @Test("A shut plate stands in at its cell, an open one not")
    func settledStates() {
        #expect(engine(.parked).plateStandIn(of: w1) == cell)
        #expect(engine(.opened).plateStandIn(of: w1) == nil)
        #expect(TilingEngine().plateStandIn(of: w1) == nil)
    }

    @Test("An opening's hold stands in at the plate's start")
    func openingHold() {
        let engine = engine(.parked)
        _ = engine.holdingPlateMotion(
            [w1: open],
            plates: [w1: cell],
            windows: [w1],
            focused: w1
        )
        #expect(engine.plateLedger.states[w1] == .opened)
        #expect(engine.isPlateHeld(w1))
        #expect(engine.plateStandIn(of: w1) == cell)
        engine.releasePlateHold(w1)
        #expect(engine.plateStandIn(of: w1) == nil)
    }

    @Test("A cover's hold leaves the overlays on the window")
    func coverHold() {
        let engine = engine(.live)
        _ = engine.holdingPlateMotion(
            [w1: park],
            plates: [w1: cell],
            windows: [w1],
            focused: nil
        )
        #expect(engine.isPlateHeld(w1))
        #expect(engine.plateStandIn(of: w1) == nil)
        engine.releasePlateHold(w1)
        #expect(engine.plateStandIn(of: w1) == cell)
    }

    @Test("An unplating opening stands in at its old cell")
    func unplatingHold() {
        let engine = engine(.parked)
        engine.cellPlates = [:]
        _ = engine.holdingPlateMotion(
            [w1: open],
            plates: [:],
            windows: [w1],
            focused: nil
        )
        #expect(engine.isPlateHeld(w1))
        #expect(engine.plateStandIn(of: w1) == cell)
        #expect(engine.takePlateMotions().first?.from == cell)
        engine.releasePlateHold(w1)
        #expect(engine.plateStandIn(of: w1) == nil)
    }

    @Test("An opening with no known cell plays nothing")
    func noCellNoPlay() {
        let engine = engine(.parked)
        engine.cellPlates = [:]
        engine.plateLedger.cells = [:]
        _ = engine.holdingPlateMotion(
            [w1: open],
            plates: [:],
            windows: [w1],
            focused: nil
        )
        #expect(!engine.isPlateHeld(w1))
        #expect(engine.plateStandIn(of: w1) == nil)
    }

    @Test("The pass records the cell an unplating opening grows from")
    func passRecordsTheCell() {
        let engine = TilingEngine()
        engine.plateLedger.plays = true
        engine.plateLedger.issued[w1] = cell
        // A cover parks the window under its plate, then lands.
        _ = engine.holdingPlateMotion(
            [w1: park],
            plates: [w1: cell],
            windows: [w1],
            focused: nil
        )
        engine.releasePlateHold(w1)
        _ = engine.takePlateMotions()
        _ = engine.holdingPlateMotion(
            [w1: park],
            plates: [w1: cell],
            windows: [w1],
            focused: nil
        )
        // The cell grows to fit: the next pass plates nothing.
        _ = engine.holdingPlateMotion(
            [w1: open],
            plates: [:],
            windows: [w1],
            focused: nil
        )
        let motion = engine.takePlateMotions().first
        #expect(motion?.kind == .open)
        #expect(motion?.from == cell)
        #expect(engine.plateStandIn(of: w1) == cell)
    }
}
