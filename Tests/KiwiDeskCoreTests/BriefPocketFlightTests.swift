import AppKit
import Testing

@testable import KiwiDeskCore

/// The brief pocket's plate flies on Core Animation, keyed through
/// the frames `BriefPocketPlan` gives, and each tick only rounds it
/// (#4016): the per-frame resize and move cost the main thread most
/// of a play.
@Suite("Brief pocket flight frames (#4016)")
struct BriefPocketFlightFramesTests {
    private let window = CGRect(x: 100, y: 120, width: 600, height: 400)
    private let pocket = CGRect(x: 20, y: 20, width: 40, height: 40)

    @Test(
        "each frame is the plan's at its own moment",
        arguments: [
            BriefPocketPlan.Direction.into, BriefPocketPlan.Direction.outOf,
        ]
    )
    func framesFollowThePlan(direction: BriefPocketPlan.Direction) {
        let timeline = BriefPocketPlan.timeline(direction, flight: 0.3)
        let frames = BriefPocketPlan.flightFrames(
            direction: direction,
            window: window,
            pocket: pocket,
            timeline: timeline
        )
        let span = timeline.flightEnd - timeline.flightBegin
        #expect(frames.count == Int((span * 60).rounded(.up)) + 1)
        for (step, frame) in frames.enumerated() {
            let t =
                timeline.flightBegin
                + span * Double(step) / Double(frames.count - 1)
            #expect(
                frame
                    == BriefPocketPlan.plateFrame(
                        at: t,
                        direction: direction,
                        window: window,
                        pocket: pocket,
                        timeline: timeline
                    )
            )
        }
    }
}

/// A plate handed its flight: keyed, not placed, and rounded alone.
/// Main-actor spend: one small window per test.
@Suite(
    "Brief pocket plate flies on Core Animation (#4016)",
    .serialized,
    .enabled(if: AppBarStyle.glassAvailable)
)
@MainActor
struct BriefPocketPlateFlightTests {
    private let frames = BriefPocketPlan.flightFrames(
        direction: .into,
        window: CGRect(x: 40, y: 30, width: 300, height: 200),
        pocket: CGRect(x: 10, y: 10, width: 40, height: 40),
        timeline: BriefPocketPlan.timeline(.into, flight: 0.3)
    )

    private func rig(
        _ ground: SwitchPlateView.Ground
    ) -> (NSWindow, SwitchPlateView) {
        let window = NSWindow(
            contentRect: CGRect(x: 200, y: 300, width: 400, height: 300),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let root = AppBarOverlay.FlippedView(
            frame: CGRect(x: 0, y: 0, width: 400, height: 300)
        )
        root.wantsLayer = true
        window.contentView = root
        window.orderFrontRegardless()
        let plate = SwitchPlateView(
            ground,
            image: NSImage(size: NSSize(width: 16, height: 16))
        )
        root.addSubview(plate)
        return (window, plate)
    }

    private func fly(
        _ plate: SwitchPlateView,
        reduceMotion: Bool = false
    ) -> Bool {
        plate.fly(
            through: frames,
            iconSides: frames.map(BriefPocketPlan.iconSide(on:)),
            begin: CACurrentMediaTime(),
            duration: 0.3,
            cornerRadius: 16,
            host: NSAppearance(named: .darkAqua)!,
            reduceMotion: reduceMotion
        )
    }

    private func values(
        _ layer: CALayer?,
        _ key: String
    ) throws -> [NSValue] {
        let animation = try #require(
            layer?.animation(forKey: key) as? CAKeyframeAnimation
        )
        return try #require(animation.values as? [NSValue])
    }

    @Test("a glass plate keys every frame and lands at the last")
    func glassKeysTheFlight() throws {
        let (window, plate) = rig(
            .init(glass: true, tint: GlassFill(hex: "#14201CB3"), frost: nil)
        )
        defer { window.close() }
        #expect(fly(plate))
        #expect(plate.frame == frames.last)
        let bounds = try values(plate.layer, "bounds").map(\.rectValue)
        #expect(bounds.map(\.size) == frames.map(\.size))
        let origins = try values(plate.layer, "position").map(\.pointValue)
        #expect(origins == frames.map(\.origin))
        let glass = try #require(plate.glass?.layer)
        #expect(glass.animation(forKey: BarMotion.followKey) != nil)
        let icon = try #require(
            plate.subviews.lazy.flatMap(Self.tree)
                .first { $0 is NSImageView }?.layer
        )
        let sides = try values(icon, "bounds").map(\.rectValue.width)
        #expect(sides == frames.map(BriefPocketPlan.iconSide(on:)))
    }

    @Test("the material keys nothing and is placed each frame")
    func materialDoesNotFly() throws {
        var shelf = KiwiShelf()
        shelf.fillColor = "#14201CB3"
        let frost = try #require(shelf.frostFill(opaque: false))
        let (window, plate) = rig(
            .init(glass: false, tint: nil, frost: frost)
        )
        defer { window.close() }
        #expect(!fly(plate))
        #expect(plate.layer?.animationKeys() ?? [] == [])
    }

    @Test("under Reduce Motion the plate keys nothing")
    func reducedDoesNotFly() throws {
        let (window, plate) = rig(
            .init(glass: true, tint: GlassFill(hex: "#14201CB3"), frost: nil)
        )
        defer { window.close() }
        #expect(!fly(plate, reduceMotion: true))
        #expect(plate.layer?.animationKeys() ?? [] == [])
        #expect(
            plate.glass?.layer?.animation(forKey: BarMotion.followKey)
                == nil
        )
    }

    @Test("rounding writes the radius and the tint's, never the frame")
    func roundTouchesOnlyTheRadius() throws {
        let (window, plate) = rig(
            .init(glass: true, tint: GlassFill(hex: "#14201CB3"), frost: nil)
        )
        defer { window.close() }
        #expect(fly(plate))
        let glass = try #require(plate.glass)
        let frame = glass.frame
        plate.round(7)
        #expect(plate.tint.gradient?.cornerRadius == 7)
        if #available(macOS 26, *) {
            #expect((glass as? NSGlassEffectView)?.cornerRadius == 7)
        }
        #expect(glass.frame == frame)
        #expect(plate.frame == frames.last)
    }

    private static func tree(_ view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(tree)
    }
}

/// A real play hands its plate to Core Animation and each tick only
/// rounds it: the call sites, not just the plate's own `fly`.
@Suite(
    "Brief pocket play flies its plate (#4016)",
    .serialized,
    .enabled(if: AppBarStyle.glassAvailable && NSScreen.main != nil)
)
@MainActor
struct BriefPocketPlayFlightTests {
    @Test("the play keys the flight and a tick only rounds")
    func playKeysAndTicksRound() throws {
        let screen = try #require(NSScreen.main)
        let display = try #require(screen.kiwiDisplayID)
        let overlay = BriefPocketOverlay()
        var now: CFTimeInterval = 100
        var tick: DisplayLinkDriver.Tick?
        overlay.clock = { now }
        overlay.icon = { _ in nil }
        overlay.makeFrames = { _, onTick in
            tick = onTick
            return nil
        }
        defer { overlay.end() }
        let request = BriefPocketOverlay.Request(
            display: display,
            screen: screen,
            direction: .into,
            window: GeometryUtils.flip(
                screen.frame,
                primaryHeight: GeometryUtils.primaryHeight
            ).insetBy(dx: 200, dy: 150),
            pocket: CGRect(x: 20, y: 20, width: 40, height: 40),
            iconPid: nil,
            markHex: "",
            plateGlass: true,
            plateTint: GlassFill(hex: "#14201CB3"),
            plateFrost: nil,
            flight: 0.3
        )
        overlay.play(request)
        let plate = try #require(
            overlay.panelContent.flatMap(Self.plate(in:))
        )
        let key = plate.layer?.animation(forKey: "bounds")
        #expect(key is CAKeyframeAnimation)
        #expect(key?.beginTime == 100)
        let landed = plate.frame
        let origin = GeometryUtils.flip(
            screen.frame,
            primaryHeight: GeometryUtils.primaryHeight
        ).origin
        let timeline = BriefPocketPlan.timeline(.into, flight: 0.3)
        for step in stride(from: 0.05, through: 0.3, by: 0.05) {
            now = 100 + step
            tick?(1.0 / 60)
            #expect(plate.frame == landed)
            let rect = BriefPocketPlan.plateFrame(
                at: step,
                direction: .into,
                window: request.window,
                pocket: request.pocket,
                timeline: timeline
            ).offsetBy(dx: -origin.x, dy: -origin.y)
            #expect(
                plate.tint.gradient?.cornerRadius
                    == BriefPocketPlan.plateRadius(for: rect)
            )
        }
    }

    private static func plate(in view: NSView) -> SwitchPlateView? {
        if let plate = view as? SwitchPlateView { return plate }
        return view.subviews.lazy.compactMap(plate(in:)).first
    }
}
