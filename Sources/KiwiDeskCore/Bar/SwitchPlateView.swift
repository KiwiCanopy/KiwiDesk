import AppKit

/// The Space switch's plate as a view kept across frames: Liquid
/// Glass, tinted as "Tint KiwiHub and plates" says, or the material
/// where glass stands down, with an optional icon at its centre. The
/// plate that flies into the pocket and out (#2680) and the drag
/// ghost (#3583) draw through it. The slide's plates (#1956) are
/// minted fresh as direct members of a pile's glass container, so
/// they take only the two statics — `surface` and `dress` — which
/// hold every decision a plate's look makes. Its ground is fixed at
/// init; a holder whose ground changes makes a new one.
@MainActor
final class SwitchPlateView: NSView {
    /// What the plate draws on: Liquid Glass or not, the Fill it
    /// wears there (nil for the untinted `.regular` glass), and the
    /// Fill it wears flat over the material.
    struct Ground: Equatable {
        let glass: Bool
        let tint: GlassFill?
        let frost: FrostFill?

        init(glass: Bool, tint: GlassFill?, frost: FrostFill?) {
            self.glass = glass
            self.tint = tint
            self.frost = frost
        }

        /// The ground a plate wears for `shelf`, `glass` being the
        /// surface's own leaf already through the gate (#2569).
        @MainActor
        init(shelf: KiwiShelf, glass: Bool) {
            let ground = LiquidGlassGate.panelGround(shelf, glass: glass)
            self.init(
                glass: glass,
                tint: shelf.glassFill(on: ground),
                frost: ground.frost
            )
        }
    }

    let ground: Ground
    private let content = NSView()
    private let icon: NSImageView?
    let tint = GlassBackdrop()
    private let plate: NSView

    /// The plate's glass, nil where it draws the material.
    var glass: NSView? { GlassPlate.isGlass(plate) ? plate : nil }
    /// The plate's material, nil where it draws glass.
    var material: NSVisualEffectView? { plate as? NSVisualEffectView }

    override var isFlipped: Bool { true }

    init(_ ground: Ground, image: NSImage?) {
        self.ground = ground
        icon = image.map { image in
            let view = NSImageView()
            view.image = image
            view.imageScaling = .scaleProportionallyUpOrDown
            return view
        }
        if let icon { content.addSubview(icon) }
        plate = Self.surface(ground, content: content)
        super.init(frame: .zero)
        wantsLayer = true
        addSubview(plate)
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// Places the plate at `rect` in its superview, drawn there with
    /// `cornerRadius` and an icon `iconSide` points square.
    func place(
        _ rect: CGRect,
        cornerRadius radius: CGFloat,
        iconSide side: CGFloat,
        host: NSAppearance
    ) {
        frame = rect
        let bounds = CGRect(origin: .zero, size: rect.size)
        content.frame = bounds
        icon?.frame = Self.iconFrame(side: side, in: bounds.size)
        // A flight's held icon keys would scale this frame again.
        for path in Self.iconKeyPaths {
            icon?.layer?.removeAnimation(forKey: path)
        }
        Self.dress(
            plate,
            on: ground,
            tint: tint,
            frame: bounds,
            cornerRadius: radius,
            host: host
        )
    }

    /// Hands a flight through `frames` to Core Animation (#4016):
    /// lays the plate out at the last frame, then keys its bounds
    /// and position, and its icon's position and scale at
    /// `iconSides`, `delay` after `clock` (media time) over
    /// `duration`, linear between frames.
    /// The glass follows through `BarMotion.followHostResize`; the
    /// plate keeps `cornerRadius` the whole flight. Returns
    /// the clock reading the keys count from, or nil, with nothing
    /// keyed, where the surface cannot follow — the material, or a
    /// shape the follow refuses: place it each frame then.
    func fly(
        through frames: [CGRect],
        iconSides: [CGFloat],
        clock: () -> CFTimeInterval,
        delay: TimeInterval,
        duration: TimeInterval,
        cornerRadius radius: CGFloat,
        host: NSAppearance,
        reduceMotion: Bool
    ) -> CFTimeInterval? {
        guard let last = frames.last, let lastSide = iconSides.last,
            frames.count == iconSides.count, let glass, let layer
        else { return nil }
        icon?.wantsLayer = true
        place(last, cornerRadius: radius, iconSide: lastSide, host: host)
        // The image draws in a sublayer sized at layout, which keyed
        // bounds never resize: lay it out at its largest side and
        // scale it down (#4016).
        let side = iconSides.max() ?? lastSide
        icon?.frame = Self.iconFrame(side: side, in: last.size)
        BarMotion.layoutStill(glass)
        // A new plate's glass builds its private layers at its first
        // display; the follow needs them now.
        window?.displayIfNeeded()
        let iconLayer = icon?.layer
        // Keys name the layers' frames as the views' own.
        guard layer.anchorPoint == .zero, layer.frame == last,
            icon.map({ $0.layer?.frame == $0.frame }) ?? true,
            iconLayer?.anchorPoint ?? .zero == .zero
        else { return nil }
        // Read after the layout and display above, which would
        // otherwise eat the flight's opening.
        let start = clock()
        let key = { (path: String, rects: [CGRect]) in
            BarMotion.pocketFlight(
                path,
                through: rects.map { rect in
                    path == "position"
                        ? NSValue(point: rect.origin)
                        : NSValue(rect: CGRect(origin: .zero, size: rect.size))
                },
                begin: start + delay,
                duration: duration,
                reduceMotion: reduceMotion
            )
        }
        guard let bounds = key("bounds", frames) else { return nil }
        layer.add(bounds, forKey: "bounds")
        guard BarMotion.followHostResize(self, glass: glass, pair: [glass])
        else {
            layer.removeAnimation(forKey: "bounds")
            return nil
        }
        if let animation = key("position", frames) {
            layer.add(animation, forKey: "position")
        }
        let icons = zip(frames, iconSides).map {
            Self.iconFrame(side: $1, in: $0.size)
        }
        let scales = iconSides.map { NSNumber(value: Double($0 / side)) }
        let iconKeys = zip(
            Self.iconKeyPaths,
            [
                icons.map { NSValue(point: $0.origin) },
                scales,
            ]
        )
        for (path, values) in iconKeys {
            guard
                let animation = BarMotion.pocketFlight(
                    path,
                    through: values,
                    begin: start + delay,
                    duration: duration,
                    reduceMotion: reduceMotion
                )
            else { continue }
            // Its model stays at the largest side: hold the last key
            // until the plate is dropped or placed again.
            animation.fillMode = .both
            animation.isRemovedOnCompletion = false
            iconLayer?.add(animation, forKey: path)
        }
        return start
    }

    /// The icon layer's keys a flight holds past its end.
    static let iconKeyPaths = ["position", "transform.scale"]

    /// The icon's frame, `side` points square, centred in `size`.
    static func iconFrame(side: CGFloat, in size: CGSize) -> CGRect {
        CGRect(
            x: (size.width - side) / 2,
            y: (size.height - side) / 2,
            width: side,
            height: side
        )
    }

    /// A plate's surface on `ground`, hosting `content`: `.clear`
    /// glass under a Fill, `.regular` glass without one, else the
    /// material wearing the Fill flat (`FrostPlate`).
    static func surface(_ ground: Ground, content: NSView) -> NSView {
        if ground.glass,
            let glass = GlassPlate.make(regular: ground.tint == nil)
        {
            GlassPlate.setContent(glass, content)
            return glass
        }
        return FrostPlate.make(content: content, fill: ground.frost)
    }

    /// Frames a `surface` at `frame` with `cornerRadius`, the Fill
    /// fading from the top through `tint`, or the glass following
    /// the Appearance pick where it wears none.
    static func dress(
        _ surface: NSView,
        on ground: Ground,
        tint: GlassBackdrop,
        frame: CGRect,
        cornerRadius radius: CGFloat,
        host: NSAppearance
    ) {
        guard GlassPlate.isGlass(surface) else {
            surface.frame = frame
            surface.layer?.cornerRadius = radius
            return
        }
        GlassPlate.update(surface, frame: frame, cornerRadius: radius)
        guard let fill = ground.tint else {
            GlassTint.followPick(surface, host: host)
            return
        }
        GlassTint.apply(
            tint,
            in: surface,
            cornerRadius: radius,
            fill: fill,
            edge: .top,
            host: host
        )
    }
}
