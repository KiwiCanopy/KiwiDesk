import AppKit
import ApplicationServices
import os

/// Start/stop lifecycle. Split from `EventLoop.swift` for file
/// size (§2); the attach path it drives lives in
/// `EventLoop+AppObservation.swift`.
extension EventLoop {
    // Starting observation is `beginScan()` plus the chunks its
    // driver runs (`EventLoop+BootScan`, #801) — there is no
    // single-call start any more, because the scan holds the run
    // loop the menu bar needs and one call cannot hand it back.
    // The windowless-app prefilter promise survives the split
    // unchanged; `beginScan` states it.

    /// Stops observing and forgets all tracked windows.
    public func stop() {
        guard isRunning else { return }
        isRunning = false
        let center = NSWorkspace.shared.notificationCenter
        for token in workspaceTokens {
            center.removeObserver(token)
        }
        workspaceTokens = []
        // An activation during the stopped span is missed with
        // the observers down, so the gate falls back to the
        // frontmost reading on restart (#1322).
        lastActivePid = nil
        lastCommandedFocus = nil
        desktopTookKey = nil
        offMain.dropDebts()
        displayWatch.stop()
        for observer in observers.values {
            observer.invalidate()
        }
        for (pid, baseline) in enhancedUIBaselines {
            if !baseline { writeEnhancedUI(pid, false) }
            onEnhancedUIRetired(pid, baseline)
        }
        observers = [:]
        awayElements.forgetAll()
        processIdentity.forgetAll()
        shadows.forgetAll()
        elements = [:]
        enhancedUIBaselines = [:]
        manualAXApplied = []
        detectedFloating = [:]
        rejudged = []
        detectedFullscreen = [:]
        detectedSubroles = [:]
        ignorePending = []
        trackedFrames = [:]
        tabCarriers = []
        removalDistrusted = [:]
        pendingRemovalRecheck = []
        lockedRemovals.refused = []
        healQuiet = [:]
        transientRetried = [:]
        drawWait.pending = [:]
        pendingRetrack = []
        // A pass in flight dies with the loop: its queue names
        // apps this run attached, and its deferred ledger names
        // work a later `start()` re-queues from scratch. The
        // interval is closed rather than dropped so a stopped
        // boot leaves no open span in Instruments.
        if let interval = bootScan.interval {
            BootSignpost.signposter.endInterval(
                bootScan.pass.signpostName,
                interval
            )
        }
        bootScan = BootScanState()
    }
}
