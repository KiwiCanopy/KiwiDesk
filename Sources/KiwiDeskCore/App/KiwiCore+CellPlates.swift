import AppKit

/// The plates' Core half (#3808): what the last pass plated becomes
/// panels, and each plate change the pass held plays under its
/// plate before the window moves.
extension KiwiCore {
    /// Wires the plate overlay; called once from bootstrap.
    func wireCellPlates() {
        plateOverlay.onPick = { [weak self] id in
            _ = self?.focusWindow(id, warp: false)
        }
        plateOverlay.onCovered = { [weak self] id in
            guard let self else { return }
            self.tiler.releasePlateHold(id)
            self.retile()
        }
    }

    /// Syncs the plates to the pass just run and plays its plate
    /// motions; runs in the retile tail.
    func updateCellPlates() {
        // Read at the site that starts motion (borders.md).
        tiler.plateLedger.plays =
            !ReduceMotion.isOn && plateOverlay.ordersPanels
        let focused = state.workspaces.lastFocused
        var specs: [WindowID: CellPlateOverlay.Spec] = [:]
        for plates in tiler.cellPlates.values {
            for (id, frame) in plates where id != focused {
                if let spec = plateSpec(id, frame: frame) {
                    specs[id] = spec
                }
            }
        }
        let flight = BriefPocketPlan.flight(
            durationMS: tiler.settings.animations.windowMS(at: appWide)
        )
        for motion in tiler.takePlateMotions() {
            let cell = motion.kind == .cover ? motion.to : motion.from
            guard let spec = plateSpec(motion.window, frame: cell) else {
                tiler.releasePlateHold(motion.window)
                continue
            }
            plateOverlay.play(motion, spec: spec, flight: flight)
        }
        plateOverlay.sync(Array(specs.values))
    }

    private func plateSpec(
        _ id: WindowID,
        frame: CGRect
    ) -> CellPlateOverlay.Spec? {
        guard let window = state.windows[id] else { return nil }
        return CellPlateOverlay.Spec(
            window: id,
            frame: frame,
            title: window.title.isEmpty ? window.appName : window.title,
            pid: window.pid,
            fill: tiler.settings.kiwishelf.fillColor
        )
    }
}
