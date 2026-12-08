import AppKit

/// On-window state mark overlay (#414, #421, ui-designer
/// 2026-07-21): sticky and floating glyphs on one plate (#1799).
@MainActor
final class StickyMarkOverlay {
    static let size: CGFloat = StickyMarkPlate.size
    static let inset: CGFloat = 6

    /// The pill's HUD timings are deliberately FIXED, not bound to
    /// the animation-duration setting (like macOS's own HUDs): the
    /// hold is a reading duration, and slowing window tiling must
    /// not make the pill crawl open. Only the snap-back `delay`
    /// tracks the setting, because it waits on a window animation.
    private static let expandDuration: TimeInterval = 0.22
    private static let holdDuration: TimeInterval = 1.6
    private static let collapseDuration: TimeInterval = 0.16
    private var panel: NSPanel?
    private let placement: PanelPlacement

    /// AppKit keeps a visible panel alive after its owner is gone,
    /// so a dropped overlay would leave it on screen (#1868).
    isolated deinit {
        panel?.orderOut(nil)
    }

    let plate = StickyMarkPlate()
    private let target: CGWindowID
    /// Outermost first; the plate draws as many as fit (#1799).
    private var glyphs: [StickyMarkManager.Glyph] = [.sticky()]
    private(set) var currentWidth: CGFloat = size
    private var pillShown = false
    private var expandWork: DispatchWorkItem?
    private var collapseWork: DispatchWorkItem?
    private(set) var lastFrame: CGRect?
    /// Whether the mark has been stacked against its window since
    /// it was last brought on screen or carried, so a steady sync
    /// can leave it to the reorder events (#2026).
    private var hasOrdered = false
    /// Whether a sync owes this mark a stack (#2026).
    var needsOrder: Bool { !hasOrdered }
    /// The cell plate panel the mark stacks above while one stands
    /// in for its window (#3814), nil to stack above the window.
    private(set) var stackAbove: Int?
    #if DEBUG
        /// Stacks performed, for the steady-sync guard (#2026).
        private(set) var orderCount = 0

        /// Test-only: the panel taken off screen from outside.
        func orderOutForTest() { panel?.orderOut(nil) }
    #endif

    init(window: CGWindowID, movePanel: @escaping PanelPlacement.Move) {
        target = window
        placement = PanelPlacement(movePanel: movePanel)
    }

    /// Stacks above `panel`, a cell plate standing in for the
    /// window, or above the window when nil; a change owes a stack.
    func setStackAbove(_ panel: Int?) {
        guard panel != stackAbove else { return }
        stackAbove = panel
        hasOrdered = false
    }

    /// Positions mark at top-right corner of `frame` (owner QA 2026-07-21).
    func update(frame: CGRect) {
        lastFrame = frame
        let panel = self.panel ?? makePanel()
        self.panel = panel
        fitGlyphs(to: frame)
        place(markRect(for: frame, width: currentWidth), in: panel)
        if !panel.isVisible {
            placement.order(panel) { panel.orderFrontRegardless() }
            // In front of every app, not against its window yet.
            hasOrdered = false
        }
    }

    /// Owes the mark a stack at the next sync: its window was
    /// carried to another Desktop, which may report no reorder.
    func oweOrder() { hasOrdered = false }

    /// Stacks mark above target window.
    func order() {
        guard let panel else { return }
        placement.order(panel) {
            panel.order(.above, relativeTo: stackAbove ?? Int(target))
        }
        hasOrdered = true
        #if DEBUG
            orderCount += 1
        #endif
    }

    /// Whether the plate carries a sticky glyph — the pills are
    /// sticky's (#1799).
    var isSticky: Bool {
        glyphs.contains { $0.kind == .sticky }
    }

    /// Draws the mark as frosted glass or the `.hudWindow` badge
    /// (#1621, #2831).
    func setGlass(_ on: Bool) {
        plate.setGlass(on)
    }

    /// Sets the glyphs, outermost first, with their colours (#445,
    /// #429, #1799).
    func setGlyphs(_ wanted: [StickyMarkManager.Glyph]) {
        guard !wanted.isEmpty else { return }
        let changed = wanted != glyphs
        glyphs = wanted
        if changed, panel != nil { applyGlyphs() }
        plate.setMarkColor(wanted[0].symbolHex)
    }

    /// Draws as many glyphs as `frame` fits (#1799).
    private func fitGlyphs(to frame: CGRect) {
        let fit = StickyMarkPlate.fittingSlots(
            glyphs.count,
            windowWidth: frame.width
        )
        if fit != plate.slotCount { applyGlyphs(slots: fit) }
        if !pillShown { currentWidth = collapsedWidth }
    }

    private var collapsedWidth: CGFloat {
        Self.size * CGFloat(plate.slotCount)
    }

    private func applyGlyphs(slots: Int? = nil) {
        let count = slots ?? plate.slotCount
        plate.symbol.image = Self.image(glyphs[0])
        let inner = count > 1 && glyphs.count > 1 ? glyphs[1] : nil
        plate.setInner(
            inner.flatMap(Self.image),
            hex: inner?.symbolHex ?? ""
        )
    }

    func hide() {
        expandWork?.cancel()
        expandWork = nil
        collapseWork?.cancel()
        collapseWork = nil
        // Retire in the collapsed state so a later re-show cannot
        // resurrect the mark mid-pill.
        pillShown = false
        currentWidth = collapsedWidth
        plate.setNameShown(false, animated: false, duration: 0)
        panel?.orderOut(nil)
        hasOrdered = false
    }

    /// Briefly expands mark into a pill after snap-back settles (#421).
    func flash(format: String, mark: SpaceMark, delay: TimeInterval) {
        guard panel != nil, lastFrame != nil else { return }
        expandWork?.cancel()
        collapseWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.expandThenHold(format: format, mark: mark)
        }
        expandWork = work
        DispatchQueue.main.asyncAfter(
            deadline: .now() + max(0, delay),
            execute: work
        )
    }

    private func expandThenHold(format: String, mark: SpaceMark) {
        guard let frame = lastFrame else { return }
        let width = min(
            plate.prepare(format: format, mark: mark),
            frame.width - Self.inset * 2
        )
        setPill(width: width, nameShown: true, on: frame)

        let work = DispatchWorkItem { [weak self] in
            guard let self, let frame = self.lastFrame else {
                return
            }
            self.setPill(
                width: self.collapsedWidth,
                nameShown: false,
                on: frame
            )
        }
        collapseWork = work
        DispatchQueue.main.asyncAfter(
            deadline: .now() + Self.holdDuration,
            execute: work
        )
    }

    private func setPill(
        width: CGFloat,
        nameShown: Bool,
        on frame: CGRect
    ) {
        currentWidth = width
        pillShown = nameShown
        let rect = markRect(for: frame, width: width)
        guard let panel, let placed = placement.frame else { return }

        if reduceMotion {
            place(rect, in: panel)
            plate.setNameShown(nameShown, animated: false, duration: 0)
            return
        }
        // The room spans where the plate rests now AND where it
        // lands, set at once: only the plate animates inside it,
        // so the pop has room at every point of the resize.
        let shown = plate.frame.offsetBy(dx: placed.minX, dy: placed.minY)
        let room = Self.panelFrame(for: shown.union(rect))
        placement.place(panel, at: room, display: true)
        plate.frame = PopRoom.plateFrame(plate: shown, in: room)
        let plateRect = PopRoom.plateFrame(plate: rect, in: room)
        NSAnimationContext.runAnimationGroup { ctx in
            let duration =
                nameShown
                ? Self.expandDuration : Self.collapseDuration
            ctx.duration = duration
            ctx.timingFunction = CAMediaTimingFunction(
                name: nameShown ? .easeOut : .easeIn
            )
            plate.animator().frame = plateRect
            plate.setNameShown(
                nameShown,
                animated: true,
                duration: duration
            )
        }
        if nameShown { popEntrance() }
    }

    /// Entrance pop animation (#421, #436; ui-designer 2026-07-22).
    private func popEntrance() {
        guard let layer = plate.layer else { return }
        let pop = CAKeyframeAnimation(keyPath: "transform")
        // About the plate's centre: a view's layer keeps AppKit's
        // corner anchor, which grew the pop up and to the right.
        pop.values = Self.popKeyframes.map {
            NSValue(
                caTransform3D: PopRoom.transform(
                    scale: $0.scale,
                    size: plate.bounds.size,
                    anchor: layer.anchorPoint
                )
            )
        }
        pop.keyTimes = Self.popKeyframes.map { NSNumber(value: $0.time) }
        pop.duration = 0.13
        pop.timingFunctions = [
            CAMediaTimingFunction(name: .easeOut),
            CAMediaTimingFunction(name: .easeIn),
        ]
        layer.add(pop, forKey: "entrancePop")
    }

    private var reduceMotion: Bool { readReduceMotion() }

    /// Reduce Motion, read live; a test pins it.
    var readReduceMotion: @MainActor () -> Bool = { ReduceMotion.isOn }

    /// Rests the plate at `mark` (screen coordinates) in a room
    /// fitted to it.
    private func place(_ mark: CGRect, in panel: NSPanel) {
        let room = Self.panelFrame(for: mark)
        placement.place(panel, at: room)
        plate.frame = PopRoom.plateFrame(plate: mark, in: room)
    }

    #if DEBUG
        /// Test-only: the pill's resize, as `flash` reaches it.
        func setPillForTest(width: CGFloat, nameShown: Bool) {
            guard let frame = lastFrame else { return }
            setPill(width: width, nameShown: nameShown, on: frame)
        }

        /// Test-only: the panel's frame.
        var panelFrameForTest: CGRect? { panel?.frame }

        /// Test-only: the panel's content view.
        var panelContentForTest: NSView? { panel?.contentView }
    #endif

    private func markRect(
        for frame: CGRect,
        width: CGFloat
    ) -> CGRect {
        // Every mark, the pocket's included, at the inset corner
        // (#2831 part 4).
        let mark = CGRect(
            x: frame.maxX - width - Self.inset,
            y: frame.minY + Self.inset,
            width: width,
            height: Self.size
        )
        return GeometryUtils.flip(
            mark,
            primaryHeight: GeometryUtils.primaryHeight
        )
    }

    private func makePanel() -> NSPanel {
        // Its glass wears the key-window rim (#2831); the flat
        // badge's `.hudWindow` is pinned active, so it reads alike.
        let panel = ActiveGlassPanel(
            contentRect: CGRect(
                x: 0,
                y: 0,
                width: Self.size,
                height: Self.size
            ),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .normal
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        // `.transient` hides the mark in Exposé/Mission Control at
        // the compositor level — it vanishes with the swipe, no
        // handler lag. `.canJoinAllSpaces` is the bars' recipe: a
        // carried sticky window (#1145) changes Desktop, and a
        // single-Desktop panel strands the mark on the origin.
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .transient,
            .fullScreenAuxiliary,
            .ignoresCycle,
        ]
        applyGlyphs()
        // The plate rides a clear room, never the content view
        // itself: a plate the panel's size clips its own pop.
        let room = NSView()
        room.addSubview(plate)
        panel.contentView = room
        return panel
    }
}
