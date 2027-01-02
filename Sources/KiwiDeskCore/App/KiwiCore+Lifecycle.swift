import AppKit
import Foundation

/// Steady-state lifecycle: the delayed startup sweep, the
/// self-rearming adoption heal, the transient re-track, and
/// teardown. Coming up is `KiwiCore+Boot`.
extension KiwiCore {
    /// The startup scan ran against cold AX trees; slow
    /// responders list windows late or mis-report subroles
    /// (see AGENTS.md). One delayed sweep re-tracks what the
    /// scan missed — session restore has remembered their
    /// spaces. If the user has not switched away meanwhile,
    /// the landing choice is re-run: the focused window may
    /// only now be resolvable to its space.
    ///
    /// Chunked and budgeted exactly like the boot scan (#801):
    /// unchunked it measured 5285 ms one second after boot, which
    /// re-broke the menu right after the scan freed it.
    ///
    /// Internal (not private): the sweep is the promise the
    /// boot prefilter's warmup skip rests on (#662), so
    /// `StartupSweepTests` drives it directly and asserts the
    /// fired task reconciles — `start()` itself is not
    /// test-drivable.
    func scheduleStartupSweep() {
        let landed = state.workspaces.activeSpace
        deferred.schedule(.startupSweep, after: .seconds(1)) {
            [weak self] in
            guard let self, self.eventLoop.isRunning,
                self.eventLoop.beginSweep()
            else { return }
            // Batched PER CHUNK, not per pass. The batching is
            // #672's (what a bulk pass discovers lands in one
            // retile, not one per window), but the sweep is no
            // longer one synchronous block: holding the deferral
            // across the whole pass leaves a window created
            // seconds after boot untiled while the mark already
            // says ready. A chunk is the
            // shortest batch that still collapses the burst.
            self.defersEventRetiles = true
            self.deferredEventRetile = false
            self.driveChunkedPass(
                onChunk: { [weak self] _ in
                    self?.foldSweepChunk()
                },
                onFinish: { [weak self] in
                    self?.finishStartupSweep(landed: landed)
                }
            )
        }
    }

    /// One chunk's discoveries land as one retile, and the
    /// deferral is re-raised for the next chunk. A chunk that
    /// skipped no retile lays nothing out; the epilogue's pass
    /// runs either way.
    ///
    /// The retile is per chunk; the z-order arm is NOT. A sweep
    /// over a hundred apps would otherwise arm dozens of times
    /// while almost every chunk discovers nothing, and in track
    /// mode each arm drains a verified raise sequence on the
    /// blocking ordered queue — holding the mouse warp for its
    /// whole span, seconds after the mark went bright.
    /// "Harmless, it re-raises the same order" is exactly the
    /// argument state-and-layout-raise-order.md ▸ "Arm narrowly"
    /// rejects, so the single arm stays in the epilogue.
    ///
    /// Internal, not private: `SweepChunkPassTests` drives it.
    func foldSweepChunk() {
        guard deferredEventRetile else { return }
        deferredEventRetile = false
        defersEventRetiles = false
        retile()
        defersEventRetiles = true
    }

    private func finishStartupSweep(landed: SpaceID?) {
        defersEventRetiles = false
        retile()
        scheduleTrackZOrderRestoreIfOverflowing()
        // The sweep budgets its apps exactly as the scan does, so
        // it owes the same completion (#803).
        drainDeferredBootApps()
        if state.workspaces.activeSpace == landed {
            activateSpaceOfFocusedWindow()
            if state.workspaces.activeSpace != landed {
                spaceSwitchRetile(asSwitch: false)
                emitSpaceChange()
            }
        }
        // Runs even when the user already switched away: a
        // hotkey space switch fires no focus event, so the seed
        // is still the only anchor source (#442).
        seedStartupFocus()
    }

    /// The default `timings.adoptionHealInterval`; the #1599 launch
    /// follow's bound is derived from it.
    nonisolated static let adoptionHealDefault: Duration = .seconds(5)

    /// The steady-state net under the one-shot sweep above
    /// (#675): every event-driven adoption path can go silent
    /// at once for a fresh-launch app (a failed observer
    /// registration emits nothing, ever), so this re-arms
    /// itself for the whole session. The work it schedules is
    /// gated — `EventLoop.healSweep` reconciles only where the
    /// WindowServer census names an untracked window — and the
    /// stored `timings.adoptionHealInterval` carries the cadence and its
    /// argument beside the value. `stop()`'s
    /// `deferred.cancelAll()` ends the chain; a later `start()`
    /// re-arms it.
    func scheduleAdoptionHeal() {
        deferred.schedule(
            .adoptionHeal,
            after: timings.adoptionHealInterval
        ) { [weak self] in
            guard let self else { return }
            guard self.eventLoop.isRunning else {
                self.scheduleAdoptionHeal()
                return
            }
            self.deferred.track(
                .adoptionHealRead,
                self.eventLoop.requestHealSweep { [weak self] in
                    self?.scheduleAdoptionHeal()
                }
            )
        }
    }

    /// Re-reads the drawn menu bars after the auto-hide pref
    /// flips (#1386) and retiles where they changed — no monitor
    /// changed, so this is not a `.displaysChanged`. Two passes:
    /// the second catches a bar drawn late.
    func scheduleMenuBarRemeasure(passes: Int = 2) {
        deferred.schedule(
            .menuBarRemeasure,
            after: .milliseconds(600)
        ) { [weak self] in
            guard let self, self.eventLoop.isRunning
            else { return }
            if DrawnMenuBars.refresh(
                bars: self.eventLoop.displayWatch.readDrawnMenuBars()
            ) {
                self.retile()
            }
            if passes > 1 {
                self.scheduleMenuBarRemeasure(passes: passes - 1)
            }
        }
    }

    /// One-shot re-track for windows the transient filters
    /// dropped mid-launch (#675); the stored
    /// `timings.transientRetrackDelay` carries the delay and its
    /// argument beside the value. Drains every pid queued since
    /// the fire was armed (`markTransientDrop` arms only from
    /// idle, so a drip of drops cannot push the deadline back).
    /// Each list is read off the main actor (#2027).
    func scheduleTransientRetrack() {
        deferred.schedule(
            .transientRetrack,
            after: timings.transientRetrackDelay
        ) { [weak self] in
            guard let self, self.eventLoop.isRunning
            else { return }
            for pid in self.eventLoop.drainPendingRetrack() {
                self.eventLoop.reconcileOffMain(
                    pid: pid,
                    app: AppRef(pid: pid)
                )
            }
        }
    }

    /// The draw wait's poll (#3828): re-arms while a window waits.
    func scheduleDrawWait() {
        deferred.schedule(
            .drawWait,
            after: timings.drawWaitPoll
        ) { [weak self] in
            guard let self, self.eventLoop.isRunning
            else { return }
            if self.eventLoop.pollDrawWaits() {
                self.scheduleDrawWait()
            }
        }
    }

    /// One-shot follow-up reconcile for apps whose sweep
    /// removal was distrusted (#1157) — its own slot, so a
    /// refusal never rides a transient drop's part-spent
    /// deadline. `coalesceTabs: false`: the pass can carry a
    /// Desktop switch's departed windows as vanished beside a
    /// late arrival at the same tiled frame, the #308 bogus
    /// re-key — a missed merge is the safe direction. Each list
    /// is read off the main actor (#2027); the gate judges the
    /// reading when it applies, as for any sweep.
    func scheduleRemovalRecheck() {
        deferred.schedule(
            .removalRecheck,
            after: timings.transientRetrackDelay
        ) { [weak self] in
            guard let self, self.eventLoop.isRunning
            else { return }
            let pids =
                self.eventLoop.drainPendingRemovalRecheck()
            for pid in pids {
                self.eventLoop.reconcileOffMain(
                    pid: pid,
                    app: AppRef(pid: pid),
                    coalesceTabs: false
                )
            }
        }
    }

    public func stop() {
        // An announced in-place restart gathers NOTHING, parked
        // windows included (#930 ruling 2): the next process
        // re-adopts them where they are. A failed relaunch leaves
        // the desk as a crash does, and its snapshot restores it.
        let inPlace = takeInPlaceRestart()
        desktopMemory.keyPress.landAll()
        keys.yieldMacOSChords()  // macOS answers ⌘⇥ again (#3136)
        tiler.motionGate.dropAll()  // the gather owns the motion (#804)
        tiler.endRowPan()  // its end must not retile later (#4515)
        dropRestoreDebt()
        // Retire focus rings first: the gather below moves windows
        // by direct AX (no animation tee), so a ring left up would
        // sit stranded over the scattered desktop.
        windowServer.stop()  // first: the ring's clear sends nothing
        borders.stop()
        stickyMarks.clear()
        overflowMarks.clear()
        plateOverlay.clear()
        tiler.plateLedger = .init()
        endVisionHold(restack: false)  // its pill has no timer
        vision.clear()
        retargetVisionAppearance(nil)  // a quit puts it back
        retireReduceTransparency()
        retireFontSet()
        retireHyperKey()
        payOwedShortcutDrops()  // nothing carries the debt (#1827)
        // A quit takes the pocket window out ahead of the capture,
        // so the gather lays it out as a plain float (#2446); an
        // in-place restart keeps it pocketed.
        if !inPlace { releasePocketForQuit() }
        // Captured BEFORE the gather moves anything: each float's
        // record is the frame the next launch gives back (#1864,
        // `StopCaptureOrderTests`).
        let captured =
            boot.reachedReady ? crash.stopCapture(inPlace: inPlace) : nil
        // Gather windows onto their owning monitors before
        // any subsystem teardown; AX must still be live here.
        if inPlace {
            onLog("stop: in-place restart — windows left in place")
        } else {
            gatherWindows()
        }
        // exec children are fire-and-forget: we do not
        // terminate or wait for them. They are re-parented to
        // launchd and finish naturally after the app exits.
        // Per-command control is available via the optional
        // timeout argument to KiwiDesk.exec(). stop() also runs
        // mid-session on an AX-permission revoke, so cancel any
        // armed timeout watchdogs — they must not SIGTERM a
        // child after teardown (a start() may reuse the launcher).
        exec.cancelWatchdogs()
        SkyLightWindowLifecycle.stop()
        windowCreates.isLive = false
        launchFollow.dropSpawn()
        arrivals.reset()
        deferred.cancelAll()
        // Its close task just went; an open match would claim the
        // next start's arrivals (#1385).
        closeCrossSession()
        clipboard.shutDown()
        mouse.stop()
        shelves.reveal.stop()
        eventLoop.stop()
        sleepWake.stop()
        socket.stop()
        // A stop of a launch that never finished booting must not
        // write the session file: `shutdownCleanly` captures live
        // state over it, and a launch cut off mid-scan holds a
        // fraction of the desk — written there it would overwrite
        // the arrangement this launch had not restored yet, and
        // the next launch would accept it (its `capturedAt` is
        // after `kern.boottime`). Unreachable while boot was
        // synchronous; a quit or a permission revoke at second 3
        // of a chunked scan reaches it.
        //
        // Keyed on the LATCH, not on `phase`: this stop is about
        // to publish `.idle`, so a second stop — quitting after a
        // mid-boot revoke — would read as "not starting" and
        // write the partial desk the first stop just protected.
        if !boot.reachedReady {
            crash.shutdownCleanly(preservingSession: true)
            onLog("stopped before ready; previous session kept")
        } else {
            // In place, the session memory a relaunch otherwise
            // starts fresh rides along (#930 ruling 5).
            crash.shutdownCleanly(inPlace: inPlace, captured: captured)
        }
        // #1230: which Space each Desktop was showing is the one
        // record here that has to outlive the process, and the
        // session file above does not carry it — it holds the
        // CURRENT Desktop's Spaces alone, so every other
        // Desktop's windows are filed at the next boot from this
        // map. Beside the session write for that reason, and
        // after it, so a throw there cannot cost both.
        persistDesktopSpaceMemory()
        // A stop mid-boot leaves the readiness signal up
        // otherwise: `deferred.cancelAll()` above killed the
        // chunk continuation, so nothing else would ever publish
        // again. A permission revoke is the live case (#802) —
        // paused management is not a boot in progress.
        defersEventRetiles = false
        // A stop mid-scan never reaches the tail that arms the
        // startup sweep, so nothing would heal a deferred rule
        // reconcile — lower it here or the rest of the session
        // silently skips them (#836).
        defersWindowRuleReconcileToSweep = false
        closeBootInterval()
        boot.publish(.idle)
    }
}
