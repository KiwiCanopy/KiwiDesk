import AppKit

/// The plates (#3808): one panel per plated window, standing in its
/// cell while the window waits parked. A plate stays on its
/// window's Desktop. It covers its window while the window parks or
/// comes back (`play`), so a slow app's jump never shows; Reduce
/// Motion lands both in one write and plays nothing.
@MainActor
final class CellPlateOverlay {
    /// One plate: its window, its cell (AX), what it shows.
    struct Spec: Equatable {
        let window: WindowID
        let frame: CGRect
        let title: String
        let pid: pid_t
        let fill: String
    }

    struct Plate {
        let panel: NSPanel
        let view: CellPlateView
        var spec: Spec
        /// It is new or changed since it was last stacked; a pass
        /// pays (#4586).
        var owesOrder = true
    }

    /// Written only here and in `CellPlateOverlay+Slide.swift`.
    var plates: [WindowID: Plate] = [:]
    /// Windows whose plate is mid-motion, by play; `sync` leaves
    /// their frame, and a superseded play's handlers stand down.
    private var playing: [WindowID: Int] = [:]
    private var plays = 0
    /// What the last `sync` wanted, which a landing settles to.
    private var wanted: [WindowID: Spec] = [:]
    /// Each screen's relayout slides, stepped on its own clock;
    /// this overlay and its `+Slide` file are the only writers.
    var slides: [DisplayID: CellPlateSlides] = [:]
    /// Builds the slides' frame clock on a plate's screen (#4069).
    var makeFrames:
        @MainActor (NSScreen, @escaping DisplayLinkDriver.Tick)
            -> DisplayLinkDriver? = {
                DisplayLinkDriver(screen: $0, onTick: $1)
            }
    var frames: [DisplayID: DisplayLinkDriver] = [:]
    var slideRound = 0
    var slideDeadline = DispatchTime(uptimeNanoseconds: 0)

    /// Off in `makeTestCore`: no panel orders in during a suite.
    var ordersPanels = true
    /// Stacks a plate's panel; a test records it instead.
    var orderPanel: @MainActor (NSPanel, _ above: Int) -> Void = {
        $0.order(.above, relativeTo: $1)
    }
    /// The Reduce Motion read, named where the motion starts.
    var reduceMotion: @MainActor () -> Bool = { ReduceMotion.isOn }
    /// Whether a plate change plays: panels order in and motion is
    /// not reduced.
    var playsMotion: Bool { ordersPanels && !reduceMotion() }
    /// A press on a plate: focus its window.
    var onPick: @MainActor (WindowID) -> Void = { _ in }
    /// A press on one of a plate's window buttons (#3854).
    var onButton: @MainActor (WindowID, CellPlateButtons.Button) -> Void = {
        _,
        _ in
    }
    /// A plate was stacked over its window: what rides the plate
    /// owes a stack above it (#3814).
    var onOrdered: @MainActor (WindowID) -> Void = { _ in }
    /// A plate now covers its window: the hold may end.
    var onCovered: @MainActor (WindowID) -> Void = { _ in }
    var icon: @MainActor (pid_t) -> NSImage? = {
        BarIconCache.icon(pid: $0)
    }

    /// AppKit keeps a visible panel alive after its owner is gone
    /// (#1868).
    isolated deinit {
        for clock in frames.values { clock.invalidate() }
        for plate in plates.values { plate.panel.orderOut(nil) }
    }

    /// Shows a plate for each spec and drops every other, save one
    /// mid-motion, which its landing settles. A shown plate moving
    /// cells rides `slide`, the windows' spring, where motion plays
    /// (#4069); a new one appears in place. A plate new or changed is
    /// stacked over its window where `restacks`, which a pass hands:
    /// the marks above it re-stack there. Otherwise it owes that to
    /// the next pass (#4586).
    func sync(_ specs: [Spec], slide: Spring?, restacks: Bool) {
        wanted = Dictionary(
            specs.map { ($0.window, $0) },
            uniquingKeysWith: { a, _ in a }
        )
        for (id, plate) in plates
        where wanted[id] == nil && playing[id] == nil {
            plate.panel.orderOut(nil)
            plates[id] = nil
            cancelSlide(id)
        }
        for spec in wanted.values {
            let shown = plates[spec.window] != nil
            var plate = plates[spec.window] ?? make(spec)
            if !shown || plate.spec != spec {
                dress(plate.view, spec)
                plate.spec = spec
                plate.owesOrder = true
            }
            // An order is a WindowServer round trip (#1962): only a
            // plate new or changed takes one.
            let needsOrder = restacks && plate.owesOrder
            plates[spec.window] = plate
            guard playing[spec.window] == nil else { continue }
            if shown, let slide, playsMotion {
                slideTo(spec.window, plate.panel, spec.frame, slide)
            } else {
                cancelSlide(spec.window)
                place(plate.panel, at: spec.frame)
            }
            if needsOrder { show(plate.panel, over: spec.window) }
        }
    }

    /// Plays `motion` with the plate dressed as `spec`, telling
    /// `onCovered` once the plate covers the window. Under Reduce
    /// Motion it only tells, at once.
    func play(
        _ motion: TilingEngine.PlateMotion,
        spec: Spec,
        flight: TimeInterval
    ) {
        let id = motion.window
        cancelSlide(id)
        guard playsMotion else {
            onCovered(id)
            return
        }
        var plate = plates[id] ?? make(spec)
        dress(plate.view, spec)
        plate.spec = spec
        plates[id] = plate
        plays += 1
        let play = plays
        playing[id] = play
        let current: @MainActor () -> Bool = { [weak self] in
            self?.playing[id] == play
        }
        let panel = plate.panel
        let fly: @MainActor () -> Void = {
            panel.animator().setFrame(Self.cocoa(motion.to), display: true)
        }
        switch motion.kind {
        case .cover:
            place(panel, at: motion.from)
            panel.alphaValue = 0
            show(panel, over: id)
            let shown: @MainActor () -> Void = {
                panel.animator().alphaValue = 1
            }
            animate(
                BriefPocketPlan.fadeIn,
                shown,
                then: { [weak self] in
                    guard current() else { return }
                    self?.onCovered(id)
                    self?.animate(
                        flight,
                        fly,
                        then: { if current() { self?.landed(id) } }
                    )
                }
            )
        case .open:
            place(panel, at: motion.from)
            panel.alphaValue = 1
            show(panel, over: id, front: true)
            let faded: @MainActor () -> Void = {
                panel.animator().alphaValue = 0
            }
            animate(
                flight,
                fly,
                then: { [weak self] in
                    guard current() else { return }
                    self?.onCovered(id)
                    self?.animate(
                        BriefPocketPlan.plateFade,
                        faded,
                        then: { if current() { self?.landed(id) } }
                    )
                }
            )
        }
    }

    /// The window number of `id`'s plate panel, nil while it has
    /// none: a stack above the plate orders against it (#3814).
    func panelNumber(for id: WindowID) -> Int? {
        guard let number = plates[id]?.panel.windowNumber, number > 0
        else { return nil }
        return number
    }

    /// Drops every plate at once: management stops.
    func clear() {
        for plate in plates.values { plate.panel.orderOut(nil) }
        plates = [:]
        playing = [:]
        wanted = [:]
        cancelAllSlides()
    }

    /// Settles a landed plate to what the last `sync` wanted: at
    /// its cell, or gone where its window opened or left.
    private func landed(_ id: WindowID) {
        playing[id] = nil
        guard let plate = plates[id] else { return }
        guard let spec = wanted[id] else {
            plate.panel.orderOut(nil)
            plates[id] = nil
            return
        }
        plate.panel.alphaValue = 1
        place(plate.panel, at: spec.frame)
        if plate.panel.level != .normal { show(plate.panel, over: id) }
    }

    private func animate(
        _ seconds: TimeInterval,
        _ changes: @escaping @MainActor () -> Void,
        then done: @escaping @MainActor () -> Void
    ) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = seconds
            context.timingFunction = CAMediaTimingFunction(
                name: .easeInEaseOut
            )
            MainActor.assumeIsolated { changes() }
        } completionHandler: {
            MainActor.assumeIsolated { done() }
        }
    }

    private func dress(_ view: CellPlateView, _ spec: Spec) {
        view.dress(
            title: spec.title,
            image: icon(spec.pid),
            fill: CellPlateFill(hex: spec.fill) ?? CellPlateFill(.black)
        )
    }

    func place(_ panel: NSPanel, at frame: CGRect) {
        let cocoa = Self.cocoa(frame)
        if panel.frame != cocoa { panel.setFrame(cocoa, display: true) }
    }

    /// Orders the plate just above its window, so it sits in the
    /// window's place in the stack, or, for an opening, above every
    /// window and under the shelf, so no raise during the play
    /// covers it.
    private func show(
        _ panel: NSPanel,
        over id: WindowID,
        front: Bool = false
    ) {
        guard ordersPanels else { return }
        panel.level = front ? BarPanel.belowShelf : .normal
        orderPanel(panel, front ? 0 : Int(id.raw))
        plates[id]?.owesOrder = false
        onOrdered(id)
    }

    private func make(_ spec: Spec) -> Plate {
        let panel = NSPanel(
            contentRect: Self.cocoa(spec.frame),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .normal
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.hidesOnDeactivate = false
        // `.transient` hides it in Mission Control, as the ring; no
        // `.canJoinAllSpaces`, so it stays on its window's Desktop.
        panel.collectionBehavior = [
            .transient, .fullScreenAuxiliary, .ignoresCycle,
        ]
        let view = CellPlateView()
        view.onPress = { [weak self] in self?.onPick(spec.window) }
        view.onButton = { [weak self] in
            self?.onButton(spec.window, $0)
        }
        panel.contentView = view
        return Plate(panel: panel, view: view, spec: spec)
    }

    static func cocoa(_ ax: CGRect) -> CGRect {
        GeometryUtils.flip(ax, primaryHeight: GeometryUtils.primaryHeight)
    }
}
