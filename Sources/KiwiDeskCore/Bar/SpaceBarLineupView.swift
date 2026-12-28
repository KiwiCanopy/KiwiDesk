import AppKit

/// The lineup cell (#4230): the whole cell is the hit target. A
/// click lists the lineups, a right-click offers New Lineup and the
/// bar's own rows, and hovering names the lineup in full.
@MainActor
final class SpaceBarLineupView: NSView {
    private(set) var lineup = SpaceBarLineup.none
    weak var glyphActions: SpaceBarGlyphActions?
    let image = NSImageView()
    let label: NSTextField = {
        let field = NSTextField(labelWithString: "")
        field.alignment = .center
        field.setAccessibilityElement(false)
        return field
    }()
    /// The hover on glass, fading with the Fill (#2645).
    let hoverFill = GlassBackdrop()
    /// The rim of its Boxed plate, as an idle Space's (#1679).
    let boxBorder = ShelfBorder.make()
    /// The mark a current lineup wears, as a current Space does.
    let accent = SheenRimView()
    let accentClip = AppBarOverlay.PassThroughFlippedView()
    private(set) var isHovered = false
    private var horizontal = true
    private var style = SpaceBarLook()
    /// A press this cell took, owed its list on the release (#2044).
    private var pressed = false

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        isHidden = true
        image.setAccessibilityElement(false)
        addSubview(hoverFill)
        addSubview(boxBorder)
        addSubview(image)
        addSubview(label)
        accentClip.wantsLayer = true
        accentClip.addSubview(accent)
        addSubview(accentClip)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("SpaceBarLineupView is code-only")
    }

    func configure(
        _ lineup: SpaceBarLineup,
        horizontal: Bool,
        style: SpaceBarLook
    ) {
        self.lineup = lineup
        self.horizontal = horizontal
        self.style = style
        setAccessibilityLabel(Self.spoken(lineup))
        needsLayout = true
        restyle()
    }

    /// The lineup's own name, or that none shows.
    static func hoverName(_ name: String?) -> String {
        name ?? L("space_bar.lineup.none", "No lineup showing")
    }

    /// Never the bare name: a "1" would sound like a Space.
    static func spoken(_ lineup: SpaceBarLineup) -> String {
        guard let name = lineup.name else { return hoverName(nil) }
        return lineup.temporary
            ? L(
                "space_bar.lineup.ax.temporary",
                "Lineup %1$@, temporary",
                name
            )
            : L("space_bar.lineup.ax", "Lineup %1$@", name)
    }

    // MARK: Drawing

    private var depth: CGFloat { horizontal ? bounds.height : bounds.width }

    override func layout() {
        super.layout()
        label.font = style.shelf.textFont(
            ofSize: style.identifierFontSize(forDepth: depth)
        )
        restyle()
        let side = SpaceBarItemView.cell(
            contentDepth: style.contentDepth(forDepth: depth)
        )
        let cell = CGRect(
            x: bounds.midX - side / 2,
            y: bounds.midY - side / 2,
            width: side,
            height: side
        )
        image.frame = backingAlignedRect(cell, options: .alignAllEdgesNearest)
        label.frame = backingAlignedRect(
            BarTextGlyph.frame(
                for: label,
                in: cell,
                band: .of(identifier: label.stringValue),
                slack: SpaceBarItemView.pad
            ),
            options: .alignAllEdgesNearest
        )
    }

    private func restyle() {
        let radius = SpaceBarItemView.boxRadius(
            look: style,
            depth: depth,
            size: bounds.size
        )
        let corners = ItemCornerMask.mask(
            shelf: style.shelf,
            first: !lineup.atEnd,
            last: lineup.atEnd,
            // Always, so the corners hold still with no lineup.
            outlined: style.activeIndicator.drawsOutline,
            horizontal: horizontal
        )
        layer?.cornerRadius = radius
        layer?.maskedCorners = corners
        hoverFill.frame = bounds
        let glass = BarHoverFill.paint(
            hoverFill,
            showsHover: isHovered,
            hex: style.hoverFillColor,
            shelf: style.shelf,
            edge: style.edge,
            cornerRadius: radius,
            corners: corners
        )
        layer?.backgroundColor = (glass ? .clear : fillColor).cgColor
        boxBorder.frame = bounds
        ShelfBorder.paint(
            boxBorder,
            shelf: style.shelf,
            surface: .box,
            under: lineup.name == nil ? nil : style.activeIndicator,
            cornerRadius: radius,
            sheen: style.sheen
        )
        styleAccent(radius: radius, corners: corners)
        styleGlyph()
    }

    /// The flat hover, else an idle Space's box under solid Boxed;
    /// on glass the overlay lays the box beneath the cell
    /// (`updateLineupGlass`).
    private var fillColor: NSColor {
        if isHovered { return NSColor(kiwiHex: style.hoverFillColor) }
        return style.hasBox ? NSColor(kiwiFill: style.fillColor) : .clear
    }

    /// The current Space's indicator; none while no lineup shows.
    private func styleAccent(radius: CGFloat, corners: CACornerMask) {
        accentClip.isHidden = lineup.name == nil
        accentClip.frame = bounds
        BarAccent.paintIndicator(
            accent,
            in: accentClip,
            hex: style.highlightColor,
            style: style,
            radius: radius,
            corners: corners
        )
    }

    private var ink: NSColor {
        if isHovered { return NSColor(kiwiHex: style.hoverItemColor) }
        return NSColor(
            kiwiHex: lineup.name == nil
                ? style.idleItemColor : style.activeItemColor
        )
    }

    private func styleGlyph() {
        switch lineup.glyph {
        case .symbol(let name):
            label.isHidden = true
            image.isHidden = false
            image.image = SymbolImage.named(name)
            image.symbolConfiguration = NSImage.SymbolConfiguration(
                pointSize: style.identifierFontSize(forDepth: depth),
                weight: SpaceBarItemView.identifierSymbolWeight
            )
            image.contentTintColor = ink
        case .text(let text, let tinted):
            image.isHidden = true
            label.isHidden = false
            label.stringValue = text
            label.textColor = tinted ? ink : .labelColor
        }
    }

    // MARK: Pointer

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(
            NSTrackingArea(
                rect: bounds,
                options: [.mouseEnteredAndExited, .activeAlways],
                owner: self
            )
        )
    }

    override func mouseEntered(with event: NSEvent) {
        setHovered(BarHoverHit.owns(self, event))
    }

    override func mouseExited(with event: NSEvent) { setHovered(false) }

    /// Re-reads the hover from where the pointer rests (#1665).
    func syncHoverToPointer() {
        setHovered(BarHoverHit.ownsPointer(self))
    }

    /// Its one hover gate: every reading goes to the peek (#1946).
    func setHovered(_ hovered: Bool) {
        glyphActions?.peek?.pointer(
            in: self,
            on: self,
            source: hovered ? .lineup(lineup.name) : nil,
            edge: style.edge
        )
        guard hovered != isHovered else { return }
        isHovered = hovered
        restyle()
    }

    /// The glyph views draw; the cell takes every click on them.
    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    override func mouseDown(with event: NSEvent) {
        guard !openControlClickMenu(event) else { return }
        pressed = true
    }

    override func mouseUp(with event: NSEvent) {
        defer { pressed = false }
        guard pressed else { return }
        if event.window != nil,
            !bounds.contains(convert(event.locationInWindow, from: nil))
        {
            return
        }
        openList()
    }

    override func accessibilityPerformPress() -> Bool {
        glyphActions?.peek?.dismiss()
        openList()
        return true
    }

    private func openList() {
        guard let menu = barContextMenus?.menu(for: .lineupList) else {
            return
        }
        // A revealed bar stays while its list is open (#761).
        glyphActions?.peek?.noteMenuAnchor(window)
        glyphActions?.present(menu, self)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        barContextMenus?.menu(for: .lineup)
    }

    override func accessibilityCustomActions()
        -> [NSAccessibilityCustomAction]?
    {
        barContextMenus?.accessibilityActions(for: .lineup)
    }
}
