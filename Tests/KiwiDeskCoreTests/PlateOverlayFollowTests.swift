import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Every window overlay rides a cell plate standing in for its
/// window (#3814): `FollowSource`'s stand-in input decides it once
/// for the ring and both marks, and the bootstrap hands all three
/// the engine's verdict through one closure. A test core whose
/// window 3 is plated by hand; no window is real.
/// `.enabled(if:)` because the retile resolves the Space's screen.
@Suite(
    "Overlays ride a cell plate (#3814)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct PlateOverlayFollowTests {
    private let w = WindowID(3)
    private let cell = CGRect(x: 720, y: 425, width: 720, height: 400)
    private let parked = CGRect(x: -719, y: 824, width: 720, height: 400)

    /// Six windows in one stack Space, window 3 plated in `cell`.
    /// Bounds pinned (#531).
    private func platedCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-plate-overlay-\(UUID().uuidString)"
                )
        )
        core.onLog = { _ in }
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1440, height: 800)
        }
        for id in 1...6 {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(UInt32(id)),
                        pid: pid_t(900_500 + id),
                        appName: "App"
                    )
                )
            )
        }
        let space = core.state.workspaces.space(of: WindowID(1))!
        _ = core.execute(
            "set_mode",
            args: [.string(space.raw), .string("stack")]
        )
        core.state.workspaces.focus(WindowID(2), in: space)
        core.retile(animated: false)
        core.tiler.cellPlates[space] = [w: cell]
        core.tiler.plateLedger.states[w] = nil
        return core
    }

    @Test("A stand-in outranks every sync input")
    func syncTakesTheStandIn() {
        #expect(
            FollowSource.syncFrame(
                spec: parked,
                held: parked,
                animating: true,
                commanded: parked,
                observed: parked.size,
                standIn: cell
            ) == cell
        )
        #expect(
            FollowSource.syncFrame(
                spec: parked,
                held: nil,
                animating: false,
                commanded: nil,
                observed: nil,
                standIn: nil
            ) == parked
        )
    }

    @Test("A stand-in stands every reported frame down")
    func reportsStandDown() {
        for source in [FollowSource.animationTick, .axEcho] {
            #expect(
                source.renderFrame(
                    reported: parked,
                    pin: nil,
                    observed: nil,
                    standIn: cell,
                    wsTracked: false,
                    animating: false
                ) == nil
            )
        }
        #expect(FollowSource.boundsFrame(parked, standIn: cell) == cell)
        #expect(FollowSource.boundsFrame(parked, standIn: nil) == parked)
    }

    /// The panel half is `CellPlateWiringNeedleTests`', since no
    /// test core orders a plate panel.
    @Test("One closure hands the ring and both marks the plate")
    func wiringReachesAllThree() throws {
        let core = platedCore()
        let want = OverlayStandIn(frame: cell, panel: nil)
        #expect(core.borders.standIn(w) == want)
        #expect(core.stickyMarks.standIn(w) == want)
        #expect(core.overflowMarks.standIn(w) == want)
        core.tiler.plateLedger.states[w] = .opened
        #expect(core.borders.standIn(w) == nil)
    }

    @Test("The sticky mark rides the plate, stacked above it")
    func stickyMarkRidesThePlate() throws {
        let core = platedCore()
        core.stickyMarks.sync([
            StickyMarkManager.Spec(window: w, frame: parked, glass: false)
        ])
        #expect(core.stickyMarks.lastFrame(w) == cell)
        core.stickyMarks.reposition(w, windowFrame: parked)
        core.stickyMarks.follow(
            w,
            windowFrame: parked,
            source: .axEcho,
            pin: nil
        )
        #expect(core.stickyMarks.lastFrame(w) == cell)
        core.stickyMarks.standIn = { _ in
            OverlayStandIn(frame: self.cell, panel: 77)
        }
        core.stickyMarks.sync([
            StickyMarkManager.Spec(window: w, frame: parked, glass: false)
        ])
        #expect(core.stickyMarks.overlays[w]?.stackAbove == 77)
    }

    @Test("The ring rides the plate")
    func ringRidesThePlate() {
        let core = platedCore()
        core.borders.sync([
            BorderManager.Spec(
                window: w,
                frame: parked,
                colorHex: "#FF0000",
                width: 4,
                cornerStyle: .rounded
            )
        ])
        #expect(core.borders.lastFrame(w) == cell)
        core.borders.reconciled(w, frame: parked)
        core.borders.follow(
            w,
            windowFrame: parked,
            source: .animationTick,
            pin: nil
        )
        #expect(core.borders.lastFrame(w) == cell)
        // The control: no plate, the same report moves the ring.
        core.borders.standIn = { _ in nil }
        core.borders.reconciled(w, frame: parked)
        #expect(core.borders.lastFrame(w) == parked)
    }
}
