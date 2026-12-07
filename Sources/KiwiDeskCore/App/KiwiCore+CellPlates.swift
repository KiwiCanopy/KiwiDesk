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
            // The play is motion the user watches: its landing
            // never waits for the hand to rest (#804), and pays
            // the owed pass; unlike a switch it owes the probe.
            self.tiler.motionGate.exemptingWatchedPlay {
                self.retile()
            }
        }
    }

    /// Whether the coming pass holds its plate changes for a play;
    /// set at the retile's head, so the pass and its play agree.
    func armPlateMotion() {
        tiler.plateLedger.plays = plateOverlay.playsMotion
    }

    /// Syncs the plates to the pass just run and plays its plate
    /// motions; runs in the retile tail. A plate stands for every
    /// plated window the pass did not open.
    func updateCellPlates() {
        var specs: [WindowID: CellPlateOverlay.Spec] = [:]
        for (space, plates) in tiler.cellPlates {
            for id in plates.keys {
                if let frame = closedPlateFrame(of: id, in: space),
                    let spec = plateSpec(id, frame: frame)
                {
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

    /// The cell `id`'s plate stands in on `space`, nil where the
    /// window is unplated or opened: a plate stands there.
    func closedPlateFrame(of id: WindowID, in space: SpaceID) -> CGRect? {
        guard tiler.plateLedger.states[id] != .opened else { return nil }
        return tiler.cellPlates[space]?[id]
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
