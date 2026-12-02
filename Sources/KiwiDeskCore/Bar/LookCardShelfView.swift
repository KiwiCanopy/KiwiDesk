import AppKit

/// A look card's shelves (#3777): the live `ShelfOverlay`,
/// `AppBarOverlay` and `SpaceBarOverlay` drawing, at rest, into one
/// view the size of the screen below the menu bar, so a look
/// picker card hosts the bars the desk would draw. Inert: it takes
/// no press, and no panel is ever ordered in.
@MainActor
public final class LookCardShelfView: NSView {
    /// The screen below the menu bar, AX: the rect this view's
    /// bounds stand for.
    public let screen: CGRect
    /// The overlays drawing here, held while their views do.
    private(set) var shelves: [ShelfOverlay] = []
    private(set) var appBars: [AppBarOverlay] = []
    private(set) var spaceBars: [SpaceBarOverlay] = []

    init(screen: CGRect) {
        self.screen = screen
        super.init(frame: CGRect(origin: .zero, size: screen.size))
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    public override var isFlipped: Bool { true }

    public override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// Keeps a section's overlay alive while its view draws here.
    func keep(_ bar: AppBarOverlay) { appBars.append(bar) }
    func keep(_ bar: SpaceBarOverlay) { spaceBars.append(bar) }

    /// Lays one shelf out with the live overlay and moves its
    /// strip into this view at `strip`, mapped from AX.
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
        let content = overlay.content
        content.removeFromSuperview()
        content.frame = CGRect(
            x: strip.minX - screen.minX,
            y: strip.minY - screen.minY,
            width: strip.width,
            height: strip.height
        )
        addSubview(content)
    }
}
