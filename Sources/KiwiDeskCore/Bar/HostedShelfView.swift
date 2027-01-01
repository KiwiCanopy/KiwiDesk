import AppKit

/// Shelves drawn at rest in a look card's view (#3777), and what
/// `SpaceShelf.picture` draws the overview's with (#4528): the live
/// `ShelfOverlay`, `AppBarOverlay` and `SpaceBarOverlay`, each shelf
/// hosted (`ShelfOverlay.hosted`) so no panel is ever made.
@MainActor
public final class HostedShelfView: LookCardChromeView {
    /// One shelf as a value: equal values draw alike in one
    /// `BarDrawEnvironment`.
    struct Shelf: Equatable {
        /// AX.
        let strip: CGRect
        let edge: AppBarEdge
        /// Before the glass gate, which the draw reads.
        let shelf: KiwiShelf
        let sheen: CGFloat
        let space: SpaceBarManager.Bar?
        let app: AppBarManager.Bar?
        let divider: ShelfArrangement.Divider?
    }

    /// The overlays drawing here, held while their views do.
    private(set) var shelves: [ShelfOverlay] = []
    private(set) var appBars: [AppBarOverlay] = []
    private(set) var spaceBars: [SpaceBarOverlay] = []

    /// Draws `next` in place of what stood here.
    func draw(_ next: [Shelf]) {
        for shelf in shelves { shelf.root.removeFromSuperview() }
        shelves = []
        appBars = []
        spaceBars = []
        for shelf in next { place(shelf) }
    }

    /// Lays one shelf out with the live overlays and places its view
    /// at its strip.
    private func place(_ shelf: Shelf) {
        var sections: [ShelfOverlay.Section] = []
        if let bar = shelf.space {
            let overlay = SpaceBarOverlay()
            overlay.show(bar)
            spaceBars.append(overlay)
            overlay.section.map { sections.append($0) }
        }
        if let bar = shelf.app {
            let overlay = AppBarOverlay()
            overlay.show(bar)
            appBars.append(overlay)
            overlay.section.map { sections.append($0) }
        }
        guard !sections.isEmpty else { return }
        let overlay = ShelfOverlay()
        overlay.hosted = true
        overlay.show(
            strip: shelf.strip,
            edge: shelf.edge,
            shelf: LiquidGlassGate.rendered(shelf.shelf),
            sheen: shelf.sheen,
            sections: sections,
            divider: shelf.divider
        )
        shelves.append(overlay)
        addSubview(overlay.root)
        overlay.root.setFrameOrigin(local(shelf.strip).origin)
    }
}
