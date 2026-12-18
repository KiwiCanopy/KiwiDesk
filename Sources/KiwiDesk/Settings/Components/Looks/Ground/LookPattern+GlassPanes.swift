import SwiftUI

/// Glass's egg (owner, 2026-12-18): the app icon's three panes set
/// into one of its sheets.
extension LookPatternPen {
    /// The sheet the egg is set into on the mocks' screen.
    static let eggFold = 3
    /// The focus colour the panes' inks were mixed for.
    private static let glassMixedFor = "#4A9816"
    /// The panes' size, in `u`.
    static let paneSize = CGSize(width: 18.8, height: 13.74)

    /// Where the egg's panes centre (owner, 2026-12-18): `18.17 u`
    /// into the `eggFold` sheet at `0.6625` of the height. Where that
    /// is not `2 u` clear of the screen's sides, the rightmost sheet
    /// whose part on the screen there holds the panes `2 u` clear,
    /// centred in that part; nil where none does.
    static func paneCentre(_ size: CGSize) -> CGPoint? {
        let u = unit(size)
        let y = size.height * 0.6625
        let shift = edgeOffset(at: y, in: size)
        let half = paneSize.width * u / 2
        let clear = u * 2
        let folds = glassFolds(size)
        if folds.indices.contains(eggFold) {
            let x = folds[eggFold].from + shift + u * 18.17
            if x - half >= clear, x + half <= size.width - clear {
                return CGPoint(x: x, y: y)
            }
        }
        for fold in folds.reversed() {
            let low = max(fold.from + shift, clear)
            let high = min(fold.to + shift, size.width - clear)
            if high - low >= 2 * half + 2 * clear {
                return CGPoint(x: (low + high) / 2, y: y)
            }
        }
        return nil
    }

    /// How far a sheet's edge stands from its place at height `y`,
    /// read off the curve `edge(at:)` draws.
    static func edgeOffset(at y: CGFloat, in size: CGSize) -> CGFloat {
        let sway = unit(size) * swayShare
        let c = edgeCurve
        let ys = (
            c[0].height * size.height, c[1].height * size.height,
            c[2].height * size.height, c[3].height * size.height
        )
        let xs = (
            c[0].swing * sway, c[1].swing * sway,
            c[2].swing * sway, c[3].swing * sway
        )
        func point(_ t: CGFloat, _ p: (CGFloat, CGFloat, CGFloat, CGFloat))
            -> CGFloat
        {
            let s = 1 - t
            return s * s * s * p.0 + 3 * s * s * t * p.1
                + 3 * s * t * t * p.2 + t * t * t * p.3
        }
        // The curve only falls, so its height is found by halving.
        var (low, high): (CGFloat, CGFloat) = (0, 1)
        for _ in 0..<40 {
            let mid = (low + high) / 2
            if point(mid, ys) < y { low = mid } else { high = mid }
        }
        return point((low + high) / 2, xs)
    }

    /// The egg: the app icon's three panes set into a sheet, each a
    /// touch darker, with a thin bevel catching the light on its top
    /// and left in the sheets' edge ink.
    func bevelledPanes(at centre: CGPoint) {
        let turn = LookAccentTurn(from: Self.glassMixedFor, to: inks.accent)
        let size = CGSize(
            width: Self.paneSize.width * u,
            height: Self.paneSize.height * u
        )
        let frame = CGRect(
            x: centre.x - size.width / 2,
            y: centre.y - size.height / 2,
            width: size.width,
            height: size.height
        )
        let corner = u * 1.79
        let gap = u * 0.806
        LookEgg.panes(
            frame,
            corner: corner,
            gap: gap,
            in: context,
            with: .color(turn.color(0, 20, 0, 0.10))
        )
        let half = gap / 2
        let panes = [
            CGRect(
                x: frame.minX,
                y: frame.minY,
                width: size.width / 2 - half,
                height: size.height
            ),
            CGRect(
                x: frame.midX + half,
                y: frame.minY,
                width: size.width / 2 - half,
                height: size.height / 2 - half
            ),
            CGRect(
                x: frame.midX + half,
                y: frame.midY + half,
                width: size.width / 2 - half,
                height: size.height / 2 - half
            ),
        ]
        let bevel: CGFloat = 1.5
        var lines = Path()
        for pane in panes {
            lines.move(
                to: CGPoint(x: pane.minX + bevel, y: pane.maxY - 2 * bevel)
            )
            lines.addLine(
                to: CGPoint(x: pane.minX + bevel, y: pane.minY + bevel)
            )
            lines.addLine(
                to: CGPoint(x: pane.maxX - 2 * bevel, y: pane.minY + bevel)
            )
        }
        var clipped = context
        clipped.clip(to: Path(roundedRect: frame, cornerRadius: corner))
        clipped.stroke(
            lines,
            with: .color(turn.color(121, 172, 88, 0.45)),
            lineWidth: bevel
        )
    }
}
