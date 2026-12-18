import SwiftUI

extension LookPatternPen {
    /// Tiler: the screen halved and halved again into lit panes, as
    /// a tiling window manager splits it.
    func tiler() {
        var dice = LookPatternDice(5)
        split(
            CGRect(x: 0, y: 0, width: w, height: h)
                .insetBy(dx: -u * 4, dy: -u * 4),
            depth: 0,
            dice: &dice
        )
    }

    private func split(
        _ rect: CGRect,
        depth: Int,
        dice: inout LookPatternDice
    ) {
        let long = max(rect.width, rect.height)
        let whole = long < u * 38 || (depth > 2 && dice.roll(0...1) < 0.22)
        guard !whole else {
            pane(rect.insetBy(dx: u * 1.1, dy: u * 1.1), dice: &dice)
            return
        }
        let part = dice.roll(0...1) < 0.5 ? 0.5 : 0.62
        let halves =
            rect.width > rect.height
            ? rect.divided(atDistance: rect.width * part, from: .minXEdge)
            : rect.divided(atDistance: rect.height * part, from: .minYEdge)
        split(halves.slice, depth: depth + 1, dice: &dice)
        split(halves.remainder, depth: depth + 1, dice: &dice)
    }

    private func pane(_ rect: CGRect, dice: inout LookPatternDice) {
        let reach = hypot(rect.midX / w, rect.midY / h)
        let light = max(0.15, 1 - reach * 0.75)
        let lit = dice.roll(0...1)
        let share = lit > 0.72 ? 0.6 : lit > 0.4 ? 0.2 : 0.07
        let path = Path(rect)
        context.fill(
            path,
            with: .linearGradient(
                Gradient(colors: [
                    inks.lit(share * light * 1.2),
                    inks.lit(share * light * 0.5),
                ]),
                startPoint: rect.origin,
                endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
            )
        )
        let hot = dice.roll(0...1) < 0.1
        let rim = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [
                accent.opacity(0.25 + 0.5 * light),
                (hot ? second : accent).opacity(hot ? 0.95 : 0.18),
            ]),
            startPoint: rect.origin,
            endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        context.stroke(path, with: rim, lineWidth: line)
        if eggs, rect.contains(at(0.58, 0.40)) { windowSplit(rect, in: rim) }
    }

    /// The egg: the tile under this point of the screen is split as
    /// the app icon's window is, in a thin line of its own rim.
    private func windowSplit(
        _ rect: CGRect,
        in rim: GraphicsContext.Shading
    ) {
        let x = rect.minX + rect.width * 0.542
        var panes = Path()
        panes.move(to: CGPoint(x: x, y: rect.minY))
        panes.addLine(to: CGPoint(x: x, y: rect.maxY))
        panes.move(to: CGPoint(x: x, y: rect.midY))
        panes.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        var faint = context
        faint.opacity = 0.55
        faint.stroke(panes, with: rim, lineWidth: line * 0.67)
    }
}
