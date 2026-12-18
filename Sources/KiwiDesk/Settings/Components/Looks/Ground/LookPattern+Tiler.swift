import SwiftUI

extension LookPatternPen {
    /// Tiler: the screen halved and halved again into lit panes, as
    /// a tiling window manager splits it.
    func tiler() {
        var dice = LookPatternDice(5)
        var tiles: [Tile] = []
        split(
            CGRect(x: 0, y: 0, width: w, height: h)
                .insetBy(dx: -u * 4, dy: -u * 4),
            depth: 0,
            dice: &dice,
            into: &tiles
        )
        let choice = Self.eggTile(
            tiles.map { ($0.rect, $0.quiet) },
            near: at(0.58, 0.40),
            on: CGRect(x: 0, y: 0, width: w, height: h),
            u: u
        )
        if eggs, let index = choice {
            windowSplit(tiles[index].rect, in: tiles[index].rim)
        }
    }

    /// A drawn tile, its rim, and whether it is neither lit bright nor
    /// rimmed in the second accent.
    private typealias Tile = (
        rect: CGRect, rim: GraphicsContext.Shading, quiet: Bool
    )

    private func split(
        _ rect: CGRect,
        depth: Int,
        dice: inout LookPatternDice,
        into tiles: inout [Tile]
    ) {
        let long = max(rect.width, rect.height)
        let whole = long < u * 38 || (depth > 2 && dice.roll(0...1) < 0.22)
        guard !whole else {
            let pane = rect.insetBy(dx: u * 1.1, dy: u * 1.1)
            let (rim, quiet) = self.pane(pane, dice: &dice)
            tiles.append((pane, rim, quiet))
            return
        }
        let part = dice.roll(0...1) < 0.5 ? 0.5 : 0.62
        let halves =
            rect.width > rect.height
            ? rect.divided(atDistance: rect.width * part, from: .minXEdge)
            : rect.divided(atDistance: rect.height * part, from: .minYEdge)
        split(halves.slice, depth: depth + 1, dice: &dice, into: &tiles)
        split(
            halves.remainder,
            depth: depth + 1,
            dice: &dice,
            into: &tiles
        )
    }

    /// Draws one tile and hands back its rim and whether it is quiet.
    private func pane(
        _ rect: CGRect,
        dice: inout LookPatternDice
    ) -> (GraphicsContext.Shading, Bool) {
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
        stroke(path, with: rim, in: context)
        return (rim, !hot && share < 0.6)
    }

    /// The tile the egg splits (owner, 2026-12-18): a quiet one wholly
    /// on `screen`, at least `8 u` on each side and no longer than
    /// three times its width, scored by its distance from `spot` and
    /// how far its shape is from the mock's 0.674:1 tile; the first of
    /// equal scores wins. On the mocks' screen it is the tile under
    /// `at(0.58, 0.40)`.
    static func eggTile(
        _ tiles: [(rect: CGRect, quiet: Bool)],
        near spot: CGPoint,
        on screen: CGRect,
        u: CGFloat
    ) -> Int? {
        var best: (score: CGFloat, index: Int)?
        for (index, tile) in tiles.enumerated() {
            let rect = tile.rect
            let shape = rect.width / rect.height
            guard tile.quiet, screen.contains(rect),
                min(rect.width, rect.height) >= u * 8,
                (1.0 / 3...3).contains(shape)
            else { continue }
            let away = hypot(rect.midX - spot.x, rect.midY - spot.y) / u
            let score = away / 10 + abs(log(shape / 0.674))
            if score < best?.score ?? .infinity { best = (score, index) }
        }
        return best?.index
    }

    /// The egg: a tile split as the app icon's window is, in a thin
    /// line of its own rim.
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
        stroke(panes, with: rim, in: faint, share: 0.67)
    }

    /// Every line Tiler draws: `share` of the pattern's one line width.
    private func stroke(
        _ path: Path,
        with rim: GraphicsContext.Shading,
        in context: GraphicsContext,
        share: CGFloat = 1
    ) {
        let line = self.line * share
        context.stroke(path, with: rim, lineWidth: line)
    }
}
