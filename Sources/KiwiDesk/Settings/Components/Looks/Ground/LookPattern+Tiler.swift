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
        if eggs, let tile = eggTile(tiles) {
            windowSplit(tile.rect, in: tile.rim)
        }
    }

    private typealias Tile = (rect: CGRect, rim: GraphicsContext.Shading)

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
            tiles.append((pane, self.pane(pane, dice: &dice)))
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

    /// Draws one tile and hands back its rim.
    private func pane(
        _ rect: CGRect,
        dice: inout LookPatternDice
    ) -> GraphicsContext.Shading {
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
        return rim
    }

    /// The tile the egg splits (owner, 2026-12-18): one wholly on the
    /// screen, at least `8 u` on each side and no longer than three
    /// times its width, scored by its distance from `at(0.58, 0.40)`
    /// and how far its shape is from the mock's 0.674:1 tile; the
    /// first of equal scores wins. On the mocks' screen it is the
    /// tile under that point.
    private func eggTile(_ tiles: [Tile]) -> Tile? {
        let spot = at(0.58, 0.40)
        let screen = CGRect(x: 0, y: 0, width: w, height: h)
        var best: (score: CGFloat, tile: Tile)?
        for tile in tiles {
            let rect = tile.rect
            let shape = rect.width / rect.height
            guard screen.contains(rect),
                min(rect.width, rect.height) >= u * 8,
                (1.0 / 3...3).contains(shape)
            else { continue }
            let away = hypot(rect.midX - spot.x, rect.midY - spot.y) / u
            let score = away / 10 + abs(log(shape / 0.674))
            if score < best?.score ?? .infinity { best = (score, tile) }
        }
        return best?.tile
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
        faint.stroke(panes, with: rim, lineWidth: line * 0.67)
    }
}
