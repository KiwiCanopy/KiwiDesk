import Foundation
import Testing

/// The cell plate's production wirings no unit test reaches
/// (#3808): the opener is the Space's focus only while it holds
/// the global focus, the pass a play releases runs past the motion
/// gate, management's stop drops every plate, and the marks
/// stack above a plate (#3814). The behavioural halves are
/// `CellPlatesTests`, `PlateLedgerTests` and
/// `PlateOverlayFollowTests`.
@Suite("Cell plate wiring needle (#3808)")
struct CellPlateWiringNeedleTests {
    private func flat(
        _ function: String,
        in file: String,
        under dir: String
    ) throws -> String {
        try SourceScan.functionBody(of: function, in: file, under: dir)
            .filter { !$0.isWhitespace }
    }

    @Test("A plate opens only for the global focus")
    func openerIsTheGlobalFocus() throws {
        // Both `layoutInput` overloads open on `state:`; the file
        // holds the one opener write, and the kept open frame is
        // read for that opener alone, inside the same guard.
        let input = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDeskCore/Tiling/TilingEngine+Layout.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(
            input.contains(
                "ifcontext.focused==state.workspaces.lastFocused{"
                    + "context.plateOpener=context.focused"
                    + "context.plateOpened=context.focused"
                    + ".flatMap(openedPlate)}"
            )
        )
    }

    /// A focus that crosses a plate owes a pass in a static
    /// layout, after the arms that already run one, so a Maximize
    /// that ends keeps its own pass (#3808). Both focus doors.
    @Test("A focus crossing a plate owes a pass at both doors")
    func focusCrossingPlateRetiles() throws {
        let root = SourceScan.repoRoot(from: #filePath)
        func source(_ path: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(path)
            ).filter { !$0.isWhitespace }
        }
        let report = try source(
            "Sources/KiwiDeskCore/App/KiwiCore+FocusEvents.swift"
        )
        #expect(
            report.contains(
                "}elseifendedMaximize{retileEndingMaximize(ended)"
                    + "}elseiffocusCrossesPlate(to:id){"
                    + "retile(animated:true)}"
            )
        )
        let command = try source(
            "Sources/KiwiDeskCore/Commands/KiwiCore+FocusRaise.swift"
        )
        #expect(
            command.contains(
                "ifendedMaximize{retileEndingMaximize(ended)"
                    + "}elseifrefocusRetile,focusCrossesPlate(to:id){"
                    + "retile(animated:true)}"
            )
        )
    }

    @Test("A play's release runs past the motion gate")
    func releaseIsExempt() throws {
        let wiring = try flat(
            "wireCellPlates",
            in: "KiwiCore+CellPlates.swift",
            under: "App"
        )
        #expect(
            wiring.contains(
                "self.tiler.motionGate.exemptingWatchedPlay{"
                    + "self.retile()}"
            )
        )
    }

    /// No test core orders a plate panel, so the slide reaches no
    /// unit test: a plate moving cells slides with the pass's own
    /// animation verdict on the windows' spring (#4069), a shown
    /// plate slides rather than snaps (#3808), and a play takes the
    /// plate from its slide.
    @Test("A plate moving cells slides with the windows")
    func movedPlateSlides() throws {
        let retile = try flat(
            "retile",
            in: "KiwiCore+Retile.swift",
            under: "App"
        )
        #expect(
            retile.contains(
                "updateCellPlates(animated:animated"
                    + "??tiler.settings.animations.onRelayout)"
            )
        )
        let update = try flat(
            "updateCellPlates",
            in: "KiwiCore+CellPlates.swift",
            under: "App"
        )
        #expect(
            update.contains(
                "slide:animated?tiler.animation.windowSpring:nil"
            )
        )
        let sync = try flat(
            "sync",
            in: "CellPlateOverlay.swift",
            under: "Borders"
        )
        #expect(
            sync.contains(
                "ifshown,letslide,playsMotion{"
                    + "slideTo(spec.window,plate.panel,spec.frame,slide)"
            )
        )
        let play = try flat(
            "play",
            in: "CellPlateOverlay.swift",
            under: "Borders"
        )
        #expect(play.contains("letid=motion.windowcancelSlide(id)"))
    }

    /// A repaint without a pass hands the plates the spring, since
    /// a sync without one places a sliding plate at its cell, and
    /// stacks nothing, which the next pass pays (#4359, #4586).
    @Test("A repaint without a pass keeps a plate's slide")
    func repaintKeepsTheSlide() throws {
        let redress = try flat(
            "redressCellPlates",
            in: "KiwiCore+CellPlates.swift",
            under: "App"
        )
        #expect(
            redress.contains(
                "slide:tiler.animation.windowSpring,restacks:false)"
            )
        )
        let repaint = try flat(
            "repaintWithoutPass",
            in: "KiwiCore+LayoutCommands.swift",
            under: "Commands"
        )
        #expect(
            repaint.contains("redressCellPlates()repaintBarsAndFloatNet(")
        )
    }

    /// A plate placed instead of slid, or dropped, drops its slide,
    /// or the next tick drags it back onto the stale flight; so
    /// does a plate no clock can step, and a stop or a screen
    /// change drops them all, a screen back under its old id
    /// taking a new clock (#4069).
    @Test("A placed plate drops its slide")
    func placeDropsTheSlide() throws {
        let sync = try flat(
            "sync",
            in: "CellPlateOverlay.swift",
            under: "Borders"
        )
        #expect(
            sync.contains(
                "else{cancelSlide(spec.window)"
                    + "place(plate.panel,at:spec.frame)}"
            )
        )
        #expect(sync.contains("plates[id]=nilcancelSlide(id)"))
        let slide = try flat(
            "slideTo",
            in: "CellPlateOverlay+Slide.swift",
            under: "Borders"
        )
        #expect(slide.contains("cancelSlide(id)place(panel,at:frame)"))
        let clear = try flat(
            "clear",
            in: "CellPlateOverlay.swift",
            under: "Borders"
        )
        #expect(clear.contains("cancelAllSlides()"))
        let handle = try flat(
            "handle",
            in: "KiwiCore+Events.swift",
            under: "App"
        )
        #expect(
            handle.contains(
                "case.displaysChanged:tiler.displaysChanged()"
                    + "overlaysFollowDisplays()"
            )
        )
        let follow = try flat(
            "overlaysFollowDisplays",
            in: "KiwiCore+CellPlates.swift",
            under: "App"
        )
        #expect(
            follow.contains(
                "borders.displaysChanged()plateOverlay.displaysChanged()"
            )
        )
        let changed = try flat(
            "displaysChanged",
            in: "CellPlateOverlay+Slide.swift",
            under: "Borders"
        )
        #expect(changed.contains("landSlides()cancelAllSlides()"))
    }

    /// The plate's slide and the windows take one spring only if
    /// the engine's windows take it too (#4069).
    @Test("The engine's windows ride the shared spring")
    func windowsRideTheSharedSpring() throws {
        let animate = try flat(
            "animate",
            in: "AnimationEngine.swift",
            under: "Animation"
        )
        let rides =
            animate.components(
                separatedBy: "spring:windowSpring,"
            ).count - 1
        #expect(rides == 2)
        #expect(!animate.contains("Spring("))
    }

    /// The opening counts a neighbour's gap as its own only if the
    /// resolve hands the layout's inner gaps on (#3808).
    @Test("The resolve hands the inner gaps to the opening")
    func resolveHandsTheGap() throws {
        let cells = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDeskCore/Layouts/CellPlates.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(
            cells.contains(
                "gap:CGSize(width:context.gaps.inner.horizontal,"
                    + "height:context.gaps.inner.vertical)"
            )
        )
    }

    @Test("Stop drops every plate and the ledger")
    func stopClears() throws {
        let stop = try flat(
            "stop",
            in: "KiwiCore+Lifecycle.swift",
            under: "App"
        )
        #expect(stop.contains("plateOverlay.clear()"))
        #expect(stop.contains("tiler.plateLedger=.init()"))
    }

    /// No test core orders a plate panel, so neither half below
    /// reaches a unit test: the marks stack above the plate's own
    /// panel, and a plate ordering owes them that stack (#3814).
    @Test("The marks stack above the plate and follow its order")
    func marksStackAboveThePlate() throws {
        let standIn = try flat(
            "overlayStandIn",
            in: "KiwiCore+OverlayLeads.swift",
            under: "App"
        )
        #expect(standIn.contains("panel:plateOverlay.panelNumber(for:id)"))
        let wiring = try flat(
            "wireCellPlates",
            in: "KiwiCore+CellPlates.swift",
            under: "App"
        )
        #expect(
            wiring.contains(
                "plateOverlay.onOrdered={[weakself]idin"
                    + "self?.oweMarkOrder(id)}"
            )
        )
    }

    /// A mark's stack above the plate orders in nowhere in a test
    /// core, so both marks are held here: the order targets the
    /// plate's panel when one is set, and a new target owes an
    /// order (#3814).
    @Test("Both marks order above the plate they record")
    func marksOrderAboveTheirTarget() throws {
        let marks = [
            ("OverflowMarkOverlay.swift", "stackAbove??Int(mark.anchor.raw)"),
            ("StickyMarkOverlay.swift", "stackAbove??Int(target)"),
        ]
        for (file, target) in marks {
            let order = try flat("order", in: file, under: "Borders")
            #expect(order.contains("relativeTo:" + target), "\(file)")
            let set = try flat("setStackAbove", in: file, under: "Borders")
            #expect(
                set.contains("stackAbove=panelhasOrdered=false"),
                "\(file)"
            )
        }
    }
}
