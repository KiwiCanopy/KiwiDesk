import AppKit

/// A look card's shelves (#3777): the live `ShelfOverlay`,
/// `AppBarOverlay` and `SpaceBarOverlay`, at rest, each shelf
/// hosted (`ShelfOverlay.hosted`) so no panel is ever made.
@MainActor
public final class LookCardShelfView: LookCardChromeView {
    /// The overlays drawing here, held while their views do.
    private(set) var shelves: [ShelfOverlay] = []
    private(set) var appBars: [AppBarOverlay] = []
    private(set) var spaceBars: [SpaceBarOverlay] = []

    /// Keeps a section's overlay alive while its view draws here.
    func keep(_ bar: AppBarOverlay) { appBars.append(bar) }
    func keep(_ bar: SpaceBarOverlay) { spaceBars.append(bar) }

    /// Lays one shelf out with the live overlay, hosted, and places
    /// its view at `strip` (AX).
    func place(
        strip: CGRect,
        edge: AppBarEdge,
        shelf: KiwiShelf,
        sheen: CGFloat,
        sections: [ShelfOverlay.Section],
        divider: ShelfArrangement.Divider?
    ) {
        guard !sections.isEmpty else { return }
        let overlay = ShelfOverlay()
        overlay.hosted = true
        overlay.show(
            strip: strip,
            edge: edge,
            shelf: shelf,
            sheen: sheen,
            sections: sections,
            divider: divider
        )
        shelves.append(overlay)
        let view = overlay.root
        addSubview(view)
        view.setFrameOrigin(local(strip).origin)
    }
}
