import AppKit

/// A plate's relayout slide on the windows' spring (#4069): each
/// screen's slides step on that screen's own frame clock, as the
/// windows' do, and a clock whose screen leaves still lands them.
extension CellPlateOverlay {
    /// Slides a shown plate to `frame` on `spring`; one in flight
    /// retargets.
    func slideTo(
        _ id: WindowID,
        _ panel: NSPanel,
        _ frame: CGRect,
        _ spring: Spring
    ) {
        let at = Self.cocoa(panel.frame)
        let sliding = slides.values.contains { $0.flights[id] != nil }
        guard at != frame || sliding else { return }
        guard let screen = panel.screen ?? ScreenList.main,
            let display = screen.kiwiDisplayID,
            let clock = clock(for: display, on: screen)
        else {
            cancelSlide(id)
            place(panel, at: frame)
            return
        }
        for other in slides.keys where other != display {
            slides[other]?.cancel(id)
        }
        slides[display, default: CellPlateSlides()]
            .slide(id, from: at, to: frame, spring: spring)
        clock.start()
        armSlideBackstop(spring)
    }

    func cancelSlide(_ id: WindowID) {
        for display in slides.keys { slides[display]?.cancel(id) }
    }

    func cancelAllSlides() {
        slides = [:]
        for clock in frames.values { clock.invalidate() }
        frames = [:]
    }

    private func clock(
        for display: DisplayID,
        on screen: NSScreen
    ) -> DisplayLinkDriver? {
        if let clock = frames[display] { return clock }
        let clock = makeFrames(screen) { [weak self] dt in
            self?.tick(display, dt)
        }
        frames[display] = clock
        return clock
    }

    private func tick(_ display: DisplayID, _ dt: TimeInterval) {
        guard var mine = slides[display] else {
            frames[display]?.stop()
            return
        }
        let moved = mine.step(dt: dt)
        slides[display] = mine.isEmpty ? nil : mine
        for (id, frame) in moved {
            if let plate = plates[id] { place(plate.panel, at: frame) }
        }
        if mine.isEmpty { frames[display]?.stop() }
    }

    /// A screen change lands every slide and drops every clock: a
    /// screen back under its old id gets a clock of its own.
    func displaysChanged() {
        landSlides()
        cancelAllSlides()
    }

    /// A clock whose screen leaves stops; its slides still land,
    /// well past the slowest spring's settle, and its clock drops.
    private func armSlideBackstop(_ spring: Spring) {
        slideRound += 1
        let round = slideRound
        let over = spring.response * 4 + 0.25
        let due = max(slideDeadline, .now() + over)
        slideDeadline = due
        DispatchQueue.main.asyncAfter(deadline: due) {
            [weak self] in
            guard let self, self.slideRound == round else { return }
            self.landSlides()
        }
    }

    /// Places every plate still sliding at its target and drops
    /// the clocks of screens gone.
    private func landSlides() {
        for display in Array(slides.keys) {
            var mine = slides[display] ?? CellPlateSlides()
            for (id, frame) in mine.landAll() {
                if let plate = plates[id] { place(plate.panel, at: frame) }
            }
            slides[display] = nil
        }
        let shown = Set(ScreenList.all.compactMap { $0.kiwiDisplayID })
        for display in Array(frames.keys) {
            frames[display]?.stop()
            if !shown.contains(display) {
                frames[display]?.invalidate()
                frames[display] = nil
            }
        }
    }
}
