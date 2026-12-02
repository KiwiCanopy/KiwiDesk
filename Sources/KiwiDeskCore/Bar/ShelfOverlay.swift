import AppKit

/// One shelf on one edge of a display (#1517, #1731): the ONE
/// panel its sections draw on — both while the bars share the
/// edge, one while they are split — the ONE plate beneath them,
/// solid or Liquid Glass with its tint, and the divider between
/// them. The sections render
/// into their own views (`SpaceBarOverlay.root`,
/// `AppBarOverlay.root`); this places them and owns the surface
/// they share, so there is one fill and no seam.
@MainActor
final class ShelfOverlay {
    /// A section to place: its view, its slot on the shelf in AX
    /// coordinates, and — in the view's own coordinates — the
    /// plate its run asks for and the span its run draws (#1779).
    struct Section {
        let view: NSView
        let slot: CGRect
        let plate: CGRect
        /// Zero falls back to the slot, so every site states it.
        let content: CGRect
    }

    /// The last input laid out.
    private(set) var drawn: Drawn?
    /// What the panel covers at rest, and what it was last asked
    /// to cover, in strip coordinates (#2497).
    private(set) var restRoom: CGRect = .zero
    var placedRoom: CGRect?
    /// The plate glide holding the room open, whose landing alone
    /// settles it.
    var roomGlide: UUID?

    private(set) var panel: NSPanel?
    /// The pocket's section, in a panel of its own (#2678).
    let pocket = ShelfPocketPiece()
    #if DEBUG
        /// Set by `ShelfManager.ordersPanels` (#1894); the pocket's
        /// panel follows it.
        var ordersPanel = true {
            didSet { pocket.ordersPanel = ordersPanel }
        }
    #endif

    /// Whether the shelf draws in a view another owner hosts — a
    /// look card's (#3777) — so it never makes a panel.
    var hosted = false

    /// AppKit keeps a visible panel alive after its owner is gone,
    /// so a dropped overlay would leave it on screen (#1868).
    isolated deinit {
        panel?.orderOut(nil)
    }

    /// The fade-out in flight, if any (#1838): its landing orders
    /// the panel out unless a show cleared it meanwhile.
    var leaving: UUID?
    /// A shelf revealed onto an empty edge (#761, #2497): it plays
    /// its reveal on appearing and its retract on leaving; set by
    /// `ShelfManager` before each show.
    var slides = false
    /// Whether the leave in flight is a retract.
    var leavingSlides = false
    /// The reveal in flight, whose landing alone ends its motion.
    var revealing: UUID?
    /// A grow or plate unfold plays, so the room holds still.
    var growing = false
    /// The handle in the content's coordinates a grow grows out of,
    /// with its growth (#2567), nil where the edge draws none (#761);
    /// set by `ShelfManager`.
    var revealMark: BarMotion.RevealMark?
    /// The plate a grow or an unfold reaches, in the content's
    /// coordinates, with its corner radius — under Boxed the boxes'
    /// span the spread reads (#761, #2556); nil before a show.
    /// Set by each show.
    var revealPlate: (frame: CGRect, radius: CGFloat)?
    /// Lands a reveal or a retract after its length — the reveal's
    /// own timer; a test hands a queue it drains by hand.
    var afterReveal: (TimeInterval, @escaping @MainActor () -> Void) -> Void =
        {
            BarMotion.afterReveal($0, $1)
        }
    /// Runs a reveal's start in the pass after the one that ordered
    /// the panel in; a test runs it inline.
    var afterCommit: (@escaping @MainActor () -> Void) -> Void = {
        BarMotion.afterCommit($0)
    }
    /// Fires once the shelf has left the screen — at once, or when
    /// its fade-out lands; `ShelfManager` retires it there.
    var onLeft: @MainActor () -> Void = {}
    /// A press on the panel, with the view it hit and its type
    /// (`ShelfPanel`).
    var onPress: @MainActor (NSView?, NSEvent.EventType) -> Void = {
        _,
        _ in
    }
    /// Whether a fade-out is in flight.
    var isLeaving: Bool { leaving != nil }
    /// The sections the last `show` brought on screen (#3388).
    private(set) var arrived: [NSView] = []
    /// Schedules a landing once the plate glide has run — the
    /// glide's own timer; a test hands a queue it drains by hand.
    var afterGlide: (@escaping @MainActor () -> Void) -> Void = {
        BarMotion.afterGroupGlide($0)
    }
    /// Sections shrinking out after they left, each stamped by its
    /// latest leave, whose landing alone removes it (#1838).
    var leavingViews: [NSView: UUID] = [:]
    /// Each section's drawn content at its last placement, in its
    /// own coordinates — where a glide starts it from (#1838).
    var placedContent: [ObjectIdentifier: CGRect] = [:]
    /// The panel's own view, sized to the room; `content` keeps
    /// the strip's size inside it (#2497).
    let root = AppBarOverlay.FlippedView()
    let content = BarMenuView()
    /// Holds both sections and the divider, above the plate.
    let stripView = BarMenuView()
    var solidPlate: NSView?
    var glassPlate: NSView?
    var glassTint: GlassBackdrop?
    /// The glass plate's box move; a test swaps it to see whether
    /// a pass asked it to travel.
    var moveFrame: BarFrameMove = BarMotion.setFrame(_:to:animated:)
    /// The plate's border (#1679), above whichever plate draws
    /// and below the strip; hidden with the plates.
    let plateBorder = ShelfBorder.make()
    let divider = NSView()
    /// The divider's grip, live only while the shelf is full.
    let handle = ShelfDividerHandle()
    /// Whether the grip is hovered or dragged, and the shelf the
    /// divider was last painted for.
    var dividerHovered = false
    var dividerShelf: KiwiShelf?
    /// The bars' context menus (#1518): the plate outside both
    /// runs answers as empty bar space, and the grip, which finds
    /// them by walking up, as the divider.
    weak var contextMenus: BarContextMenus? {
        didSet {
            content.contextMenus = contextMenus
            stripView.contextMenus = contextMenus
        }
    }

    var isVisible: Bool { panel?.isVisible == true }

    /// Lays the shelf out over `strip` (AX coordinates) on `edge`
    /// with `shelf` as rendered — glass already gated by
    /// `LiquidGlassGate` — and shows it, fading in where it appears
    /// (#1838); `sheen` paints the plate's border with the ramp
    /// (#1644). `arrived` then names the sections it brought on
    /// screen.
    func show(
        strip: CGRect,
        edge: AppBarEdge,
        shelf: KiwiShelf,
        sheen: CGFloat,
        sections: [Section],
        divider range: ShelfArrangement.Divider? = nil,
        pocket mount: ShelfPocketPiece.Mount? = nil
    ) {
        arrived = []
        guard !sections.isEmpty, strip.width >= 1, strip.height >= 1
        else {
            hide(animated: true)
            return
        }
        let next = Drawn(
            strip: strip,
            edge: edge,
            shelf: shelf,
            sheen: sheen,
            sections: sections,
            divider: range,
            pocket: mount,
            primaryHeight: GeometryUtils.primaryHeight,
            environment: .current
        )
        // A shown, settled shelf asked again for what it already
        // lays out moves nothing (#1901).
        if panel?.isVisible == true, leaving == nil, drawn == next {
            WorkMeter.shared.add(\.shelfShowsSkipped)
            return
        }
        drawn = next
        // A hosted shelf draws in its host's view, panel-less.
        let panel = hosted ? nil : self.panel ?? makePanel()
        if hosted { makeViews() } else { self.panel = panel }
        // A shelf appearing fades in where it lands; one already on
        // screen glides to its new placement (#1517), and one fading
        // out fades back (#1838).
        let glides = panel?.isVisible == true
        let fadesBack = glides && leaving != nil
        // Read before the room moves the content's model (#2497).
        let inFlight = BarMotion.revealShift(of: content)
        let hadPocket = pocket.isMounted
        let slidesBack = fadesBack && leavingSlides
        arrived = Self.arrivals(
            sections,
            shownBefore: glides && !fadesBack,
            on: stripView,
            leaving: leavingViews
        )
        leaving = nil
        stripView.frame = CGRect(origin: .zero, size: strip.size)
        let horizontal = edge.isHorizontal
        let depth = horizontal ? strip.height : strip.width
        let plate = Self.plateFrame(
            sections: sections,
            strip: strip,
            horizontal: horizontal,
            shelf: shelf
        )
        let radius = shelf.resolvedCornerRadius(forThickness: depth)
        restRoom = Self.restingRoom(
            plate: plate,
            sections: sections,
            strip: strip,
            horizontal: horizontal
        )
        // A hosted shelf mounts no pocket: its piece makes a panel.
        pocket.take(hosted ? nil : mount, strip: strip)
        defer {
            syncPocketPanel(
                joined: !hadPocket && pocket.isMounted && glides,
                left: hadPocket && !pocket.isMounted,
                animated: glides
            )
        }
        // Boxed draws no plate: its grow and unfold both spread over
        // the boxes' span (#2556).
        revealPlate = revealPlate(plate ?? restRoom, radius: radius)
        let travels = BarMotion.shelfGlideLength > 0
        if glides, travels {
            standGlideStarts(sections, in: strip, horizontal: horizontal)
        }
        BarMotion.runPlateGlide {
            place(
                sections,
                in: strip,
                horizontal: horizontal,
                animated: glides
            )
            layoutPlate(
                plate,
                edge: edge,
                shelf: shelf,
                sheen: sheen,
                radius: radius,
                animated: glides
            )
            layoutDivider(
                sections: sections,
                strip: strip,
                shelf: shelf,
                horizontal: horizontal,
                animated: glides
            )
            pocket.placeView(animated: glides)
            if fadesBack, !slidesBack {
                setContentAlpha(1, animated: true)
            }
        }
        // Its landing scheduled after the sections' own (#2497).
        if glides, travels { holdRoomForGlide() } else { settleRoom() }
        if slidesBack { revealIn(from: inFlight) }
        layoutHandle(
            range: range,
            divider: Self.dividerFrame(
                slots: sections.map(\.slot),
                contents: sections.map(\.content),
                strip: strip,
                horizontal: horizontal
            ),
            horizontal: horizontal
        )
        if let panel, !panel.isVisible {
            #if DEBUG
                guard ordersPanel else { return }
            #endif
            if slides {
                panel.orderFrontRegardless()
                revealIn(ordering: true)
                return
            }
            guard travels else {
                panel.orderFrontRegardless()
                return
            }
            // Shown transparent and committed so, laid out already,
            // so the fade starts from it (#1838).
            BarMotion.standCommitted {
                setContentAlpha(0, animated: false)
                panel.orderFrontRegardless()
            }
            BarMotion.runPlateGlide {
                setContentAlpha(1, animated: true)
            }
        }
    }

    /// Orders the shelf out — after fading out where `animated`
    /// and the glide has a length (#1838), the sections its
    /// managers hid drawing on until it lands — and fires `onLeft`
    /// once it has left. Returns whether this call began the
    /// leave; false where a fade is already running, which keeps
    /// its own landing.
    @discardableResult
    func hide(animated: Bool = false) -> Bool {
        guard let panel, panel.isVisible else {
            cutReveal()
            leaving = nil
            onLeft()
            return true
        }
        if animated, slides { return retractOut() }
        cutReveal()
        guard animated, BarMotion.shelfGlideLength > 0 else {
            leaving = nil
            panel.orderOut(nil)
            pocket.orderOut()
            setContentAlpha(1, animated: false)
            onLeft()
            return true
        }
        // A fade already running keeps its landing: every bar
        // refresh inside the glide asked again, and a restarted
        // fade never landed on a lively Space (device, #1838).
        guard leaving == nil else { return false }
        for view in stripView.subviews
        where view !== divider && view !== handle {
            view.isHidden = false
        }
        let token = UUID()
        leaving = token
        BarMotion.runPlateGlide {
            setContentAlpha(0, animated: true)
        }
        afterGlide { [weak self] in
            guard let self, self.leaving == token else { return }
            self.leaving = nil
            self.panel?.orderOut(nil)
            self.pocket.orderOut()
            self.setContentAlpha(1, animated: false)
            self.onLeft()
        }
        return true
    }
}
