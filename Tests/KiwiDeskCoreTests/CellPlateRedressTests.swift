import AppKit
import Testing

@testable import KiwiDeskCore

/// A shelf fill set by command, alone or with a palette, reaches the
/// plates on screen with no layout pass (#4359), and so does its
/// window's new title (#4586). One window plated by
/// hand; no panel orders in and no window is real.
@Suite("The standing plates take a change with no pass", .serialized)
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
        paint(core, "kiwishelf.set_fill_color", fill)
    }

    /// Runs `command`, which repaints and runs no pass.
    private func paint(
        _ core: KiwiCore,
        _ command: String,
        _ value: String
    ) {
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        let response = core.execute(
            command,
            args: [.string(value)]
        )
        #expect(response.isSuccess, "\(response.error ?? "")")
        let counts = meter.snapshot(reset: false).counts
        #expect(counts.retiles + counts.passesHeld == 0)
        #expect(counts.barRenders > 0)
        #expect(counts.borderSyncs > 0)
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

    @Test("A palette's fill reaches a standing plate")
    func paletteReachesThePlate() throws {
        let core = try makeCore()
        let before = try #require(core.plateOverlay.plates[plated])
        let palette = try #require(
            core.bundledPalettes.first {
                let fill = $0.colors["kiwishelf.fill_color"]
                return fill != nil && fill != before.spec.fill
            }
        )
        paint(core, "palette.apply", palette.name)
        let after = try #require(core.plateOverlay.plates[plated])
        #expect(after.spec.fill == palette.colors["kiwishelf.fill_color"])
    }

    /// No bar is painted here, so the plate alone asks for the
    /// refresh.
    @Test("A title change reaches a standing plate (#4586)")
    func titleReachesThePlate() throws {
        let core = try makeCore()
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        core.handle(.windowTitleChanged(plated, "New title"))
        #expect(core.deferred.task(for: .barTitleRefresh) != nil)
        core.runBarTitleRefresh()
        let plate = try #require(core.plateOverlay.plates[plated])
        #expect(plate.spec.title == "New title")
        #expect(plate.view.accessibilityLabel() == "New title")
        let counts = meter.snapshot(reset: false).counts
        #expect(counts.retiles + counts.passesHeld == 0)
    }

    /// Some apps retitle many times a second (#4586).
    @Test("A title change with no plate of its own schedules nothing")
    func titleWithoutAPlateIsFree() throws {
        let core = try makeCore()
        core.handle(.windowTitleChanged(other, "New title"))
        #expect(core.deferred.task(for: .barTitleRefresh) == nil)
        let bare = try makeCore(shown: false)
        bare.handle(.windowTitleChanged(plated, "New title"))
        #expect(bare.deferred.task(for: .barTitleRefresh) == nil)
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
