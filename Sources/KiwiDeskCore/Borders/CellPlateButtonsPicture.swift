import AppKit

/// A cell plate's close and minimize buttons as a picture at rest, for
/// a small plate in the Space overview (#4528). It takes no press and
/// never lights up.
public struct CellPlateButtonsPicture: Equatable {
    /// Below this a button reads as a speck.
    static let leastDiameter: CGFloat = 5
    private static let leastRim: CGFloat = 0.5

    private let scale: CGFloat
    private let ground: CellPlateButtonFace.Ground

    /// For a plate drawn at `scale` on a fill that wants light ink or
    /// dark; nil where the buttons would be too small. Reads Reduce
    /// transparency and Increase Contrast, so make it anew each draw.
    @MainActor
    public init?(scale: CGFloat, lightInk: Bool) {
        guard CellPlateButtons.diameter * scale >= Self.leastDiameter
        else { return nil }
        self.scale = scale
        ground = .live(lightInk: lightInk)
    }

    /// Where the pair stands on a plate of `size`, clear of `content`;
    /// nil where the desk's own rule leaves it out.
    @MainActor
    public func frame(on size: CGSize, clearOf content: CGRect) -> CGRect? {
        let grow = CGAffineTransform(scaleX: 1 / scale, y: 1 / scale)
        return CellPlateButtons.frame(
            on: size.applying(grow),
            icon: content.applying(grow)
        )?.applying(CGAffineTransform(scaleX: scale, y: scale))
    }

    @MainActor
    public func image() -> NSImage {
        let grow = CGAffineTransform(scaleX: scale, y: scale)
        let buttons = CellPlateButtons.Button.allCases
        let pair = buttons.map(CellPlateButtons.circle)
            .reduce(CGRect.null) { $0.union($1) }
        return NSImage(size: pair.size.applying(grow), flipped: true) { _ in
            for button in buttons {
                CellPlateButtonFace.draw(
                    button,
                    in: CellPlateButtons.circle(button).applying(grow),
                    lit: false,
                    held: false,
                    on: ground,
                    rim: max(Self.leastRim, CellPlateButtonFace.rim * scale)
                )
            }
            return true
        }
    }
}
