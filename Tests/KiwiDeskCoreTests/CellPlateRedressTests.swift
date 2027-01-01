import AppKit
import Testing

@testable import KiwiDeskCore

/// A shelf fill set by command reaches the plates on screen with no
/// layout pass (#4359). One window plated by hand; no panel orders
/// in and no window is real.
@Suite("A look command dresses the standing plates (#4359)", .serialized)
@MainActor
struct CellPlateRedressTests {
    private let plated = WindowID(3)
    private let other = WindowID(4)
    private let cell = CGRect(x: 720, y: 425, width: 720, height: 400)
    private let fill = "#335577"

    /// A core whose ledger plates window 3 in `cell`; the plate is
    /// on screen where `shown`.
    private func makeCore(shown: Bool = true) throws -> KiwiCore {
        let core = makeTestCore()
        core.onLog = { _ in }
        for id in [plated, other] {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(id: id, pid: 900_500, appName: "App")
                )
            )
        }
        let space = try #require(core.state.workspaces.space(of: plated))
        core.tiler.cellPlates = [space: [plated: cell]]
        core.tiler.plateLedger.states[plated] = .parked
        if shown { core.updateCellPlates(animated: false) }
        return core
    }

    private func setFill(_ core: KiwiCore) {
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        let response = core.execute(
            "kiwishelf.set_fill_color",
            args: [.string(fill)]
        )
        #expect(response.isSuccess, "\(response.error ?? "")")
        let counts = meter.snapshot(reset: false).counts
        #expect(counts.retiles + counts.passesHeld == 0)
    }

    @Test("A fill set by command reaches a standing plate")
    func fillReachesThePlate() throws {
        let core = try makeCore()
        let before = try #require(core.plateOverlay.plates[plated])
        let frame = before.panel.frame
        #expect(before.spec.fill != fill)
        setFill(core)
        let after = try #require(core.plateOverlay.plates[plated])
        #expect(after.spec.fill == fill)
        #expect(after.panel === before.panel)
        #expect(after.panel.frame == frame)
        let want = try #require(CellPlateFill(hex: fill))
        #expect(after.view.layer?.backgroundColor == want.color.cgColor)
    }

    /// The overlay is empty while management stops, though the last
    /// pass's cells still stand in the engine.
    @Test("A fill set by command raises no plate")
    func raisesNoPlate() throws {
        let core = try makeCore(shown: false)
        #expect(!core.tiler.standingPlates().isEmpty)
        setFill(core)
        #expect(core.plateOverlay.plates.isEmpty)
    }
}
