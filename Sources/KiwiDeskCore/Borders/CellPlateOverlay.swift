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

    private struct Plate {
        let panel: NSPanel
        let view: CellPlateView
        var spec: Spec
    }

    private var plates: [WindowID: Plate] = [:]
    /// Windows whose plate is mid-motion; `sync` leaves their frame.
    private var playing: Set<WindowID> = []

    /// Off in `makeTestCore`: no panel orders in during a suite.
    var ordersPanels = true
    /// The Reduce Motion read, named where the motion starts.
    var reduceMotion: @MainActor () -> Bool = { ReduceMotion.isOn }
    /// A press on a plate: focus its window.
    var onPick: @MainActor (WindowID) -> Void = { _ in }
    /// A plate now covers its window: the hold may end.
    var onCovered: @MainActor (WindowID) -> Void = { _ in }
    var icon: @MainActor (pid_t) -> NSImage? = {
        BarIconCache.icon(pid: $0)
    }

    /// AppKit keeps a visible panel alive after its owner is gone
    /// (#1868).
    isolated deinit {
        for plate in plates.values { plate.panel.orderOut(nil) }
    }

    /// The windows a plate stands for now.
    var shown: Set<WindowID> { Set(plates.keys) }

    /// Shows a plate for each spec and drops every other, save one
    /// mid-motion, which its landing settles.
    func sync(_ specs: [Spec]) {
        let wanted = Dictionary(
            specs.map { ($0.window, $0) },
            uniquingKeysWith: { a, _ in a }
        )
        for (id, plate) in plates
        where wanted[id] == nil && !playing.contains(id) {
            plate.panel.orderOut(nil)
            plates[id] = nil
        }
        for spec in wanted.values {
            var plate = plates[spec.window] ?? make(spec)
            if plate.spec != spec || plates[spec.window] == nil {
                dress(plate.view, spec)
                plate.spec = spec
            }
            plates[spec.window] = plate
            guard !playing.contains(spec.window) else { continue }
            place(plate.panel, at: spec.frame)
            show(plate.panel, over: spec.window)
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
        guard !reduceMotion(), ordersPanels else {
            onCovered(id)
            return
        }
        var plate = plates[id] ?? make(spec)
        dress(plate.view, spec)
        plate.spec = spec
        plates[id] = plate
        playing.insert(id)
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
                    self?.onCovered(id)
                    self?.animate(flight, fly, then: { self?.landed(id) })
                }
            )
        case .open:
            place(panel, at: motion.from)
            panel.alphaValue = 1
            show(panel, over: id)
            let faded: @MainActor () -> Void = {
                panel.animator().alphaValue = 0
            }
            animate(
                flight,
                fly,
                then: { [weak self] in
                    self?.onCovered(id)
                    self?.animate(
                        BriefPocketPlan.plateFade,
                        faded,
                        then: { self?.landed(id) }
                    )
                }
            )
        }
    }

    /// Drops every plate at once.
    func clear() {
        for plate in plates.values { plate.panel.orderOut(nil) }
        plates = [:]
        playing = []
    }

    private func landed(_ id: WindowID) {
        playing.remove(id)
        guard let plate = plates[id] else { return }
        plate.panel.alphaValue = 1
        // The next sync places it again, or drops an opened one.
        if plate.spec.window == id { place(plate.panel, at: plate.spec.frame) }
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
            fill: NSColor(kiwiFill: spec.fill).withAlphaComponent(1)
        )
    }

    private func place(_ panel: NSPanel, at frame: CGRect) {
        let cocoa = Self.cocoa(frame)
        if panel.frame != cocoa { panel.setFrame(cocoa, display: true) }
    }

    /// Orders the plate just above its window, so it sits in the
    /// window's place in the stack.
    private func show(_ panel: NSPanel, over id: WindowID) {
        guard ordersPanels else { return }
        panel.order(.above, relativeTo: Int(id.raw))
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
        panel.contentView = view
        return Plate(panel: panel, view: view, spec: spec)
    }

    private static func cocoa(_ ax: CGRect) -> CGRect {
        GeometryUtils.flip(ax, primaryHeight: GeometryUtils.primaryHeight)
    }
}
