import AppKit

/// A show that moves no frame redraws content alone (#2086, owner
/// ruling): a focus change re-tints the Space items' glyphs and
/// renames the front segment, whose length is fixed, so the run,
/// its glass and the shelf around it stay where they are.
extension SpaceBarOverlay {
    /// Where the last render placed the front segment: its start,
    /// and where its name may end — the axis while pinned, else the
    /// viewport's end at the CURRENT scroll offset, which a manual
    /// scroll moves without a render.
    struct FrontPlacement: Equatable {
        let after: CGFloat
        let pinnedBound: CGFloat?
        let viewport: CGFloat

        func nameBound(scrollOffset: CGFloat) -> CGFloat {
            pinnedBound ?? viewport + scrollOffset
        }
    }

    /// Whether `next` draws every frame `last` drew: the same slot,
    /// look and items in the same places at the same lengths, and a
    /// front segment of the same extent on both or neither.
    func keepsGeometry(_ last: Shown, _ next: Shown) -> Bool {
        guard last.strip == next.strip, last.style == next.style,
            last.stateMarkColors == next.stateMarkColors,
            (last.frontApp == nil) == (next.frontApp == nil),
            last.lineup == next.lineup,
            last.items.count == next.items.count,
            zip(last.items, next.items).allSatisfy(Self.samePlace)
        else { return false }
        let style = LiquidGlassGate.rendered(next.style)
        let horizontal = style.edge.isHorizontal
        let depth = horizontal ? next.strip.height : next.strip.width
        let extent = { (app: SpaceBarItemView.App?) in
            self.frontExtent(
                app,
                depth: depth,
                horizontal: horizontal,
                style: style
            )
        }
        guard extent(last.frontApp) == extent(next.frontApp)
        else { return false }
        let lengths = { (items: [Item]) in
            Self.itemLengths(
                items,
                depth: depth,
                look: style,
                frontFollows: next.frontApp != nil,
                lineup: next.lineup
            )
        }
        return lengths(last.items) == lengths(next.items)
    }

    private static func samePlace(_ old: Item, _ new: Item) -> Bool {
        old.identity == new.identity && old.active == new.active
            && old.spaceGlyph == new.spaceGlyph
            && old.marker == new.marker
            // A collapse's peek is content (#1945): only its count
            // and presence place anything.
            && old.collapse?.windows == new.collapse?.windows
    }

    /// Reconfigures the items that changed since `last` and the
    /// front segment in place, then lets the shelf re-read its
    /// hover and peek, which skip a show that repeats.
    func redrawContent(since last: Shown, at front: FrontPlacement) {
        guard let state = lastShown else { return }
        let style = LiquidGlassGate.rendered(state.style)
        let horizontal = style.edge.isHorizontal
        for (index, item) in state.items.enumerated()
        where index < itemViews.count && item != last.items[index] {
            configure(
                itemViews[index],
                item,
                horizontal: horizontal,
                style: style,
                stateMarkColors: state.stateMarkColors
            )
        }
        // A segment gliding shut stays on its glide (#1903).
        if state.frontApp != nil || !frontLeaving {
            renderFrontSegment(
                state.frontApp,
                after: front.after,
                strip: state.strip,
                nameBound: front.nameBound(scrollOffset: scrollOffset),
                style: style,
                horizontal: horizontal
            )
        }
        if let run = scrollRun {
            scrollRun = ScrollRun(
                items: state.items,
                frames: run.frames,
                lengths: run.lengths,
                entries: run.entries,
                front: run.front,
                total: run.total,
                viewport: run.viewport,
                gap: run.gap,
                depth: run.depth,
                horizontal: run.horizontal,
                strip: run.strip,
                style: run.style,
                content: run.content,
                rides: run.rides,
                frontApp: run.frontApp == nil ? nil : state.frontApp,
                frontStart: run.frontStart
            )
        }
        onRendered()
    }

    /// One item view's content — the render's and the redraw's.
    func configure(
        _ view: SpaceBarItemView,
        _ item: Item,
        horizontal: Bool,
        style: SpaceBarLook,
        stateMarkColors: StateMarkColors
    ) {
        view.configure(
            identity: item.identity,
            spaceGlyph: item.spaceGlyph,
            apps: item.apps,
            active: item.active,
            horizontal: horizontal,
            style: style,
            stateMarkColors: stateMarkColors,
            before: item.before,
            after: item.after,
            drawn: item.drawn,
            marker: item.marker,
            collapse: item.collapse
        )
    }
}
