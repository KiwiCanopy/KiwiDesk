import AppKit

/// One page of the plate strip (#1956): each pile in a glass
/// container of its own, so overlapping glass reads as glass on
/// glass rather than as stacked slabs, and the page clipped to its
/// own screen-sized frame.
extension SpaceSlideOverlay {
    func pageView(
        _ drawing: Page.Drawing,
        at offset: CGFloat,
        in current: Play
    ) -> NSView {
        let bounds = CGRect(origin: .zero, size: current.screen.size)
        let page = NSView(
            frame: CGRect(
                origin: Self.pageOrigin(offset, current.axis),
                size: bounds.size
            )
        )
        page.wantsLayer = true
        page.layer?.masksToBounds = true
        let piles = Dictionary(grouping: drawing.plates, by: \.pile)
        for pile in piles.keys.sorted() {
            let members = piles[pile] ?? []
            let views = members.map { plateView($0, drawing, in: current) }
            page.addSubview(pileView(views, bounds: bounds, drawing, current))
        }
        return page
    }

    /// A pile's plates, back to front, in one glass container —
    /// or a plain view where the plates are material.
    private func pileView(
        _ views: [NSView],
        bounds: CGRect,
        _ drawing: Page.Drawing,
        _ current: Play
    ) -> NSView {
        let content = NSView(frame: bounds)
        for view in views { content.addSubview(view) }
        guard drawing.ground.glass, let container = GlassPlate.makeContainer()
        else {
            return content
        }
        GlassTint.followPick(
            container,
            host: current.panel.effectiveAppearance
        )
        container.frame = bounds
        GlassPlate.setContainerContent(container, content)
        return container
    }

    /// One plate: Liquid Glass — `.clear` wearing the Fill under
    /// "Tint KiwiHub and plates", `.regular` otherwise (#2569) —
    /// or, where the gate stands glass down, `FrostPlate`'s
    /// material, wearing the Fill flat under the toggle and dark
    /// where the Appearance pick is otherwise — with the
    /// app icon centred
    /// on the part of the window the page shows, wherever it fits
    /// (#2837).
    private func plateView(
        _ plate: SpaceSlidePlan.Plate,
        _ drawing: Page.Drawing,
        in current: Play
    ) -> NSView {
        let rect = local(plate.frame, in: current)
        let content = NSView(frame: CGRect(origin: .zero, size: rect.size))
        if let pid = plate.iconPid,
            let spot = SpaceSlidePlan.iconRect(on: content.bounds),
            let image = drawing.icons[pid]
        {
            let view = NSImageView(frame: spot)
            view.image = image
            view.imageScaling = .scaleProportionallyUpOrDown
            content.addSubview(view)
        }
        let ground = drawing.ground
        let surface = SwitchPlateView.surface(ground, content: content)
        SwitchPlateView.dress(
            surface,
            on: ground,
            tint: GlassBackdrop(),
            frame: rect,
            cornerRadius: SpaceSlidePlan.cornerRadius,
            host: current.panel.effectiveAppearance
        )
        return surface
    }

    /// What every plate of a play draws on.
    static func ground(of current: Play) -> SwitchPlateView.Ground {
        SwitchPlateView.Ground(
            glass: current.glass,
            tint: current.tint,
            frost: current.frost
        )
    }
}
