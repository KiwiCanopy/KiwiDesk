import AppKit
import QuartzCore

/// The plate slide's staging (#1956): a play's views, its sticky
/// holes, its pages and its panel per screen.
extension SpaceSlideOverlay {
    /// A fresh play on `press.display`'s panel, ordered in for it.
    func start(_ press: Press) -> Play {
        retireGonePanels()
        let panel = panels[press.display] ?? Self.makePanel()
        panels[press.display] = panel
        if panel.frame != press.screen {
            panel.setFrame(press.screen, display: false)
        }
        let bounds = CGRect(origin: .zero, size: press.screen.size)
        let root = NSView(frame: bounds)
        root.wantsLayer = true
        root.layer?.opacity = 0
        let holeHost = NSView(frame: bounds)
        holeHost.wantsLayer = true
        root.addSubview(holeHost)
        let strip = NSView(frame: bounds)
        strip.wantsLayer = true
        holeHost.addSubview(strip)
        panel.contentView = root
        if !panel.isVisible { present(panel) }
        let play = Play(
            display: press.display,
            panel: panel,
            screen: press.screen,
            axis: press.axis,
            fader: root.layer ?? CALayer(),
            holeHost: holeHost,
            strip: strip,
            glass: press.glass,
            tint: press.tint,
            frost: press.frost,
            pace: press.pace,
            space: press.space
        )
        Self.wearActiveLook(play)
        return play
    }

    /// A tinted play's panel wears the key-window rim (#2569).
    static func wearActiveLook(_ play: Play) {
        (play.panel as? ActiveGlassPanel)?.wearsActiveLook =
            play.tint != nil
    }

    /// The sticky windows stay on screen above the plates: a hole
    /// in the strip's host, fixed to the screen while it moves.
    func setHoles(_ holes: [CGRect], in current: Play) {
        guard !holes.isEmpty else {
            current.holeHost.layer?.mask = nil
            return
        }
        let bounds = current.holeHost.bounds
        let path = CGMutablePath()
        path.addRect(bounds)
        for hole in holes { path.addRect(local(hole, in: current)) }
        let mask = CAShapeLayer()
        mask.frame = bounds
        mask.path = path
        mask.fillRule = .evenOdd
        current.holeHost.layer?.mask = mask
    }

    /// Draws `plates` as the page at `offset`, keeping a page that
    /// shows them already: a burst's next press leaves the page the
    /// last one brought in.
    func replacePage(
        at offset: CGFloat,
        with plates: [SpaceSlidePlan.Plate],
        in current: inout Play
    ) {
        let drawing = Page.Drawing(
            plates: plates,
            icons: Dictionary(
                plates.compactMap { plate in
                    plate.iconPid.flatMap { pid in
                        icon(pid).map { (pid, $0) }
                    }
                },
                uniquingKeysWith: { first, _ in first }
            ),
            ground: Self.ground(of: current),
            dark: current.panel.effectiveAppearance.bestMatch(
                from: [.aqua, .darkAqua]
            ) == .darkAqua
        )
        let old = current.pages[offset]
        guard old?.drawing != drawing else { return }
        old?.view.removeFromSuperview()
        let view = pageView(drawing, at: offset, in: current)
        current.strip.addSubview(view)
        current.pages[offset] = Page(view: view, drawing: drawing)
    }

    /// Drops every page farther than one page from the strip's
    /// path, so a long burst keeps a bounded strip.
    func prunePages(_ current: inout Play) {
        let low = min(current.motion.from, current.target)
        let high = max(current.motion.from, current.target)
        let reach = current.pageLength - 1
        for (offset, page) in current.pages
        where offset < low - reach || offset > high + reach {
            page.view.removeFromSuperview()
            current.pages[offset] = nil
        }
    }

    /// Drops the panel of a screen no longer connected; its last
    /// play's end took it off the screen.
    private func retireGonePanels() {
        let live = Set(ScreenList.all.compactMap(\.kiwiDisplayID))
        panels = panels.filter { live.contains($0.key) }
    }

    private static func makePanel() -> NSPanel {
        let panel = BarPanel.configure(
            ActiveGlassPanel(
                contentRect: .zero,
                styleMask: BarPanel.styleMask,
                backing: .buffered,
                defer: true
            )
        )
        panel.level = BarPanel.belowShelf
        panel.ignoresMouseEvents = true
        // On every Desktop: a play may cross a Desktop switch.
        panel.collectionBehavior = [
            .transient, .ignoresCycle, .canJoinAllSpaces, .stationary,
        ]
        return panel
    }
}
