import AppKit

/// The plates' Core half (#3808): what the last pass plated becomes
/// panels, and each plate change the pass held plays under its
/// plate before the window moves.
extension KiwiCore {
    /// Wires the plate overlay; called once from bootstrap.
    func wireCellPlates() {
        plateOverlay.onPick = { [weak self] id in
            self?.openPlate(id)
        }
        eventLoop.sheetFocus.awaits = { [weak self] pid in
            self?.awaitsPlateSheet(pid) ?? false
        }
        eventLoop.sheetFocus.onParent = { [weak self] id in
            self?.openPlateUnderSheet(id)
        }
        plateOverlay.onButton = { [weak self] id, button in
            self?.pressPlateButton(id, button)
        }
        plateOverlay.onOrdered = { [weak self] id in
            self?.oweMarkOrder(id)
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

    /// Opens a plated window as a click on its plate does.
    func openPlate(_ id: WindowID) {
        _ = focusWindow(id, warp: false)
    }

    /// Marks KiwiDesk's close press on `id`'s standing plate.
    func markPlateClose(_ id: WindowID) {
        tiler.notePlateClose(
            id,
            mark: PlateCloseMark(
                at: wallClock(),
                focus: state.workspaces.lastFocused
            )
        )
    }

    /// Whether a window of `pid`'s carries a live close mark.
    func awaitsPlateSheet(_ pid: pid_t) -> Bool {
        tiler.livePlateCloses(now: wallClock()).contains {
            state.windows[$0]?.pid == pid
        }
    }

    /// Opens a window whose app put a sheet over it after
    /// KiwiDesk pressed its close (#3876), spending the mark, while
    /// its plate stands and the user has not acted since: an app's
    /// own sheet, or one after a press or a focus move, leaves the
    /// focus alone.
    func openPlateUnderSheet(_ id: WindowID) {
        guard let mark = tiler.takePlateClose(id, now: wallClock()),
            state.workspaces.lastFocused == mark.focus,
            !(lastLeftClick.map { $0.at > mark.at } ?? false),
            state.windows[id] != nil,
            tiler.standingPlates()[id] != nil
        else { return }
        onLog("sheet over plated w\(id.raw) — opening it")
        openPlate(id)
    }

    /// Whether the coming pass holds its plate changes for a play;
    /// set at the retile's head, so the pass and its play agree.
    func armPlateMotion() {
        tiler.plateLedger.plays = plateOverlay.playsMotion
    }

    /// Syncs the plates to the pass just run and plays its plate
    /// motions; runs in the retile tail. A plate stands for every
    /// plated window the pass did not open; one moving cells slides
    /// with the windows where the pass `animated`.
    func updateCellPlates(animated: Bool) {
        let specs = standingPlateSpecs()
        let flight = BriefPocketPlan.flight(
            durationMS: tiler.settings.animations.windowMS(at: appWide)
        )
        for motion in tiler.takePlateMotions() {
            let cell = motion.kind == .cover ? motion.to : motion.from
            guard let spec = plateSpec(motion.window, frame: cell) else {
                tiler.releasePlateHold(motion.window)
                continue
            }
            // An opening's ring waits for its window, never the
            // cell the plate grows out of (#3808).
            if motion.kind == .open, plateOverlay.playsMotion {
                holdRingThroughLanding(
                    motion.window,
                    target: motion.to,
                    lands: flight
                )
            }
            plateOverlay.play(motion, spec: spec, flight: flight)
        }
        plateOverlay.sync(
            specs,
            slide: animated ? tiler.animation.windowSpring : nil,
            restacks: true
        )
    }

    /// Hands the plates on screen the current look and title, where
    /// no pass runs (#4359, #4586). It raises no new plate, and takes
    /// the spring so that a plate mid-slide keeps sliding. It owes
    /// the next pass any stacking.
    func redressCellPlates() {
        plateOverlay.sync(
            standingPlateSpecs().filter {
                plateOverlay.plates[$0.window] != nil
            },
            slide: tiler.animation.windowSpring,
            restacks: false
        )
    }

    private func standingPlateSpecs() -> [CellPlateOverlay.Spec] {
        tiler.standingPlates().compactMap { id, frame in
            plateSpec(id, frame: frame)
        }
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

    /// The window overlays' share of a screen change: the rings, and
    /// the plates' slides, whose clocks a screen back would reuse
    /// stale (#4069).
    func overlaysFollowDisplays() {
        borders.displaysChanged()
        plateOverlay.displaysChanged()
    }
}
