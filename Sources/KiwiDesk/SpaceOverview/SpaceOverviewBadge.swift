import AppKit
import KiwiDeskCore

/// The round badge at the pointer (#4528): how many windows the hand
/// holds, or the sign of a swap.
@MainActor
final class SpaceOverviewBadge {
    enum Face: Equatable {
        case count(Int)
        case swap
    }

    private struct Drawn: Equatable {
        let face: Face
        let fill: CGColor
        let ink: CGColor?
        let scale: CGFloat
    }

    let layer = CALayer()
    private(set) var face: Face?
    private var drawn: Drawn?

    private let side: CGFloat
    /// In the ink's colour round the disc: one of the two shows on any
    /// picture.
    private let rim: CGFloat
    private let points: CGFloat

    init(side: CGFloat = 20, rim: CGFloat = 1.5, points: CGFloat = 12) {
        self.side = side
        self.rim = rim
        self.points = points
    }

    /// Black or white on the user's own focus colour, whichever
    /// `contrastingGlyph` picks while it stands out 3 to 1.
    static func ink(on fill: NSColor) -> NSColor {
        let pick = fill.contrastingGlyph
        let hexes = (pick == .white ? "#FFFFFF" : "#000000", fill.kiwiRGBA)
        guard let own = hexes.1,
            let ratio = ColorVision.contrast(hexes.0, own.hexString()),
            ratio < 3
        else { return pick }
        return pick == .white ? .black : .white
    }

    /// Nil hides it. `middle` is the disc's; no `ink` takes the one
    /// `ink(on:)` picks.
    func draw(
        _ next: Face?,
        at middle: CGPoint,
        fill: CGColor = .clear,
        ink: CGColor? = nil,
        scale: CGFloat = 2
    ) {
        face = next
        layer.isHidden = next == nil
        guard let next else { return }
        let wanted = Drawn(face: next, fill: fill, ink: ink, scale: scale)
        if wanted != drawn {
            drawn = wanted
            let image = image(next, fill, ink)
            layer.contentsScale = scale
            layer.contents = image?.layerContents(forContentsScale: scale)
            layer.bounds.size = image?.size ?? .zero
        }
        let size = layer.bounds.size
        layer.frame = CGRect(
            origin: CGPoint(
                x: middle.x - size.width / 2,
                y: middle.y - size.height / 2
            ),
            size: size
        )
    }

    /// Nil for a fill AppKit cannot read: no badge, not a made-up one.
    private func image(
        _ face: Face,
        _ fill: CGColor,
        _ own: CGColor?
    ) -> NSImage? {
        let (side, rim) = (side, rim)
        guard let solid = NSColor(cgColor: fill)?.withAlphaComponent(1)
        else { return nil }
        let ink = own.flatMap(NSColor.init(cgColor:)) ?? Self.ink(on: solid)
        let content = content(face, ink)
        let width = max(side, content.size.width + side / 2)
        let size = CGSize(width: width + 2 * rim, height: side + 2 * rim)
        return NSImage(size: size, flipped: false) { rect in
            ink.setFill()
            let round = rect.height / 2
            NSBezierPath(roundedRect: rect, xRadius: round, yRadius: round)
                .fill()
            solid.setFill()
            let disc = rect.insetBy(dx: rim, dy: rim)
            NSBezierPath(
                roundedRect: disc,
                xRadius: disc.height / 2,
                yRadius: disc.height / 2
            ).fill()
            content.draw(
                in: CGRect(
                    x: rect.midX - content.size.width / 2,
                    y: rect.midY - content.size.height / 2,
                    width: content.size.width,
                    height: content.size.height
                )
            )
            return true
        }
    }

    private func content(_ face: Face, _ ink: NSColor) -> NSImage {
        switch face {
        case .swap:
            let look = NSImage.SymbolConfiguration(
                pointSize: points - 2,
                weight: .semibold
            ).applying(.init(paletteColors: [ink]))
            return NSImage(
                systemSymbolName: "arrow.left.arrow.right",
                accessibilityDescription: nil
            )?.withSymbolConfiguration(look) ?? NSImage()
        case .count(let number):
            let words = NSAttributedString(
                string: "\(number)",
                attributes: [
                    .font: NSFont.monospacedDigitSystemFont(
                        ofSize: points,
                        weight: .semibold
                    ),
                    .foregroundColor: ink,
                ]
            )
            return NSImage(size: words.size(), flipped: false) { rect in
                words.draw(in: rect)
                return true
            }
        }
    }
}
