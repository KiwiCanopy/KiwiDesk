import AppKit

/// A window's three buttons as a picture, for a small panel in the
/// Space overview (#4528): in macOS's colours on the selected one, in
/// one grey on the others. It takes no press and never lights up.
public struct CellPlateButtonsPicture: Equatable {
    /// Below this a button reads as a speck.
    static let leastDiameter: CGFloat = 5
    /// Close, minimize and zoom, as a window has them: a desk plate
    /// has no zoom button (#3854), a picture of a window does.
    static let count = 3
    private static let rim: CGFloat = 0.5
    static let zoom = NSColor(
        srgbRed: 0.157,
        green: 0.784,
        blue: 0.251,
        alpha: 1
    )

    private let scale: CGFloat
    private let lightInk: Bool
    private let isSelected: Bool
    private let outlined: Bool

    /// For a panel drawn at `scale` on a fill that wants light ink or
    /// dark; nil where the buttons would be too small. Reads Increase
    /// Contrast, so make it anew each draw.
    @MainActor
    public init?(scale: CGFloat, lightInk: Bool, isSelected: Bool) {
        guard CellPlateButtons.diameter * scale >= Self.leastDiameter
        else { return nil }
        self.scale = scale
        self.lightInk = lightInk
        self.isSelected = isSelected
        outlined = LiquidGlassGate.increasesContrast
    }

    /// Where they stand on a panel of `size`, clear of each of
    /// `content`; nil where the desk's own rule leaves them out.
    @MainActor
    public func frame(
        on size: CGSize,
        clearOf content: [CGRect]
    ) -> CGRect? {
        let back = CGAffineTransform(scaleX: 1 / scale, y: 1 / scale)
        let places = (content.isEmpty ? [.null] : content).map {
            CellPlateButtons.frame(
                on: size.applying(back),
                icon: $0.applying(back),
                count: Self.count
            )
        }
        guard !places.contains(nil) else { return nil }
        return places.first??
            .applying(CGAffineTransform(scaleX: scale, y: scale))
    }

    @MainActor
    public func image() -> NSImage {
        let side = CellPlateButtons.diameter * scale
        let pitch = CellPlateButtons.pitch * scale
        let ink: NSColor = lightInk ? .white : .black
        let fills =
            isSelected
            ? [
                CellPlateButtonFace.colour(.close),
                CellPlateButtonFace.colour(.minimize), Self.zoom,
            ]
            : Array(
                repeating: ink.withAlphaComponent(0.4),
                count: Self.count
            )
        let edge: NSColor? =
            outlined
            ? ink : isSelected ? ink.withAlphaComponent(0.25) : nil
        let size = CGSize(
            width: side + CGFloat(Self.count - 1) * pitch,
            height: side
        )
        return NSImage(size: size, flipped: true) { _ in
            for (index, fill) in fills.enumerated() {
                let circle = CGRect(
                    x: CGFloat(index) * pitch,
                    y: 0,
                    width: side,
                    height: side
                )
                fill.setFill()
                NSBezierPath(ovalIn: circle).fill()
                guard let edge else { continue }
                edge.setStroke()
                let ring = NSBezierPath(
                    ovalIn: circle.insetBy(
                        dx: Self.rim / 2,
                        dy: Self.rim / 2
                    )
                )
                ring.lineWidth = Self.rim
                ring.stroke()
            }
            return true
        }
    }
}
