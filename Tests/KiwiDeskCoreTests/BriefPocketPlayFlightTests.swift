import AppKit
import Testing

@testable import KiwiDeskCore

/// A real play hands its plate to Core Animation at the pocket end's
/// radius and a tick writes nothing to it: the call sites, not just
/// the plate's own `fly`.
@Suite(
    "Brief pocket play flies its plate (#4016)",
    .serialized,
    .enabled(if: AppBarStyle.glassAvailable && NSScreen.main != nil)
)
@MainActor
struct BriefPocketPlayFlightTests {
    /// A play on the primary screen with a fake clock and a captured
    /// tick. While `stepping`, each read moves the clock a second and
    /// notes whether the plate's glass had its layers then.
    @MainActor
    private final class Rig {
        let overlay = BriefPocketOverlay()
        var now: CFTimeInterval = 100
        var stepping = false
        var reads: [CFTimeInterval: Bool] = [:]
        var tick: DisplayLinkDriver.Tick?
        let request: BriefPocketOverlay.Request
        let origin: CGPoint

        init(
            _ direction: BriefPocketPlan.Direction,
            reduced: Bool,
            icon: NSImage? = nil
        ) throws {
            let screen = try #require(NSScreen.screens.first)
            let ax = GeometryUtils.flip(
                screen.frame,
                primaryHeight: GeometryUtils.primaryHeight
            )
            origin = ax.origin
            request = BriefPocketOverlay.Request(
                display: try #require(screen.kiwiDisplayID),
                screen: screen,
                direction: direction,
                window: ax.insetBy(dx: 200, dy: 150),
                pocket: CGRect(x: 20, y: 20, width: 40, height: 40),
                iconPid: icon == nil ? nil : 1,
                markHex: "",
                plateGlass: true,
                plateTint: GlassFill(hex: "#14201CB3"),
                plateFrost: nil,
                flight: 0.3
            )
            overlay.clock = { [unowned self] in
                guard stepping else { return now }
                now += 1
                // The play is not stored yet: find its plate on screen.
                let find = BriefPocketPlayFlightTests.plate
                reads[now] =
                    NSApp.windows.lazy
                    .compactMap { $0.contentView.flatMap(find) }
                    .first?.glass?.layer != nil
                return now
            }
            overlay.reduceMotion = { reduced }
            overlay.icon = { _ in icon }
            overlay.makeFrames = { [unowned self] _, onTick in
                tick = onTick
                return nil
            }
        }

        func plate() throws -> SwitchPlateView {
            try #require(
                overlay.panelContent.flatMap(BriefPocketPlayFlightTests.plate)
            )
        }

        /// The plan's frame at `t`, local to the panel.
        func planned(at t: TimeInterval) -> CGRect {
            BriefPocketPlan.plateFrame(
                at: t,
                direction: request.direction,
                window: request.window,
                pocket: request.pocket,
                timeline: BriefPocketPlan.timeline(
                    request.direction,
                    flight: request.flight
                )
            ).offsetBy(dx: -origin.x, dy: -origin.y)
        }
    }

    @Test(
        "the play keys the flight at the pocket's radius; ticks write nothing",
        arguments: [
            BriefPocketPlan.Direction.into, BriefPocketPlan.Direction.outOf,
        ]
    )
    func playKeysAndTicksWriteNothing(
        direction: BriefPocketPlan.Direction
    ) throws {
        let rig = try Rig(direction, reduced: false)
        defer { rig.overlay.end() }
        rig.stepping = true
        rig.overlay.play(rig.request)
        rig.stepping = false
        let plate = try rig.plate()
        let timeline = BriefPocketPlan.timeline(direction, flight: 0.3)
        let key = try #require(
            plate.layer?.animation(forKey: "bounds") as? CAKeyframeAnimation
        )
        // The keys count from a reading taken once the glass was laid
        // out and displayed, and the play's ticks from the same one.
        let begin = key.beginTime - timeline.flightBegin
        #expect(rig.reads[begin] == true)
        let landed = plate.frame
        let glassFrame = plate.glass?.frame
        // The end that touches the pocket, whichever way it flies.
        let radius = BriefPocketPlan.plateRadius(
            for: BriefPocketPlan.markFrame(in: rig.request.pocket)
        )
        for step in stride(from: 0.05, through: timeline.end, by: 0.05) {
            rig.now = begin + step
            rig.tick?(1.0 / 60)
            #expect(plate.frame == landed)
            #expect(plate.glass?.frame == glassFrame)
            #expect(plate.tint.gradient?.cornerRadius == radius)
            if #available(macOS 26, *) {
                #expect(
                    (plate.glass as? NSGlassEffectView)?.cornerRadius
                        == radius
                )
            }
        }
    }

    @Test(
        "the icon draws at the plate's size through the flight",
        arguments: [
            BriefPocketPlan.Direction.into, BriefPocketPlan.Direction.outOf,
        ]
    )
    func iconFollowsTheFlight(
        direction: BriefPocketPlan.Direction
    ) throws {
        let rig = try Rig(
            direction,
            reduced: false,
            icon: NSImage(size: NSSize(width: 16, height: 16))
        )
        defer { rig.overlay.end() }
        rig.overlay.play(rig.request)
        let plate = try rig.plate()
        let icon = try #require(
            Self.tree(plate).first { $0 is NSImageView }?.layer
        )
        let sides = BriefPocketPlan.flightFrames(
            direction: direction,
            window: rig.request.window,
            pocket: rig.request.pocket,
            timeline: BriefPocketPlan.timeline(direction, flight: 0.3),
            in: rig.origin
        ).map(BriefPocketPlan.iconSide(on:))
        #expect(Set(sides).count > 1)
        // The image draws in the icon's sublayers at their laid-out
        // size; only a transform carries that drawing along.
        let drawing = try #require(icon.sublayers)
        try #require(!drawing.isEmpty)
        let drawn = drawing.map(\.bounds.width)
        let key = try #require(
            icon.animation(forKey: "transform.scale")
                as? CAKeyframeAnimation
        )
        let scales = try #require(key.values as? [NSNumber])
        for width in drawn {
            #expect(
                zip(scales, sides).allSatisfy {
                    abs(CGFloat($0.doubleValue) * width - $1) < 1e-6
                } && scales.count == sides.count
            )
        }
    }

    @Test("under Reduce Motion a play keys nothing and ticks place")
    func reducedPlayPlaces() throws {
        let rig = try Rig(.into, reduced: true)
        defer { rig.overlay.end() }
        rig.overlay.play(rig.request)
        let plate = try rig.plate()
        #expect(plate.layer?.animation(forKey: "bounds") == nil)
        rig.now = 100 + 0.15
        rig.tick?(1.0 / 60)
        let planned = rig.planned(at: 0.15)
        #expect(
            abs(plate.frame.minX - planned.minX) < 1e-6
                && abs(plate.frame.minY - planned.minY) < 1e-6
                && abs(plate.frame.width - planned.width) < 1e-6
                && abs(plate.frame.height - planned.height) < 1e-6
        )
    }

    private static func tree(_ view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(tree)
    }

    private static func plate(in view: NSView) -> SwitchPlateView? {
        if let plate = view as? SwitchPlateView { return plate }
        return view.subviews.lazy.compactMap(plate(in:)).first
    }
}
