import AppKit
import ApplicationServices
import os

/// Window reconciliation — the safety net that syncs tracked windows
/// against an app's live AX window list. Split from `EventLoop.swift`
/// for file size (§2); the tracking primitives it leans on and the
/// native-tab coalescing (`reconcileTabsAndSweep`, EventLoop+Tabs)
/// live in their own files.
extension EventLoop {
    /// Syncs tracked windows with the app's live AX window list.
    /// Removes windows that closed or minimized, and picks up windows
    /// we missed (e.g. deminiaturized). Safety net for macOS's
    /// unreliable AX notifications — without it, closed windows keep
    /// occupying layout slots. `coalesceTabs` is false on a bulk
    /// `reconcileAll` (native-Space switch / reload / wake), where
    /// same-app windows across spaces tile to identical frames and
    /// must not merge (#308). `prefetched` is a list read off
    /// the main actor (`reconcileOffMain`, #1930). False only
    /// where `prefetched` skipped a hidden app's list and the live
    /// seam says unhidden: nothing was swept, and a read is owed.
    @discardableResult
    func reconcile(
        pid: pid_t,
        app: AppRef,
        coalesceTabs: Bool = true,
        prefetched: PrefetchedWindows? = nil
    ) -> Bool {
        // Per-app timing (#672): mirrors `attach` — the window
        // list and warmup below are the same blocking AX calls,
        // and the startup sweep runs this for every app.
        let name = app.bundleID ?? app.name
        let signposter = BootSignpost.signposter
        let span = signposter.beginInterval(
            "reconcile",
            id: signposter.makeSignpostID(),
            "\(name, privacy: .public)"
        )
        let begin = ContinuousClock.now
        defer {
            signposter.endInterval("reconcile", span)
            let ms = begin.duration(to: .now).wholeMilliseconds
            if ms >= BootSignpost.slowSpanMs {
                onLog("slow reconcile: \(name) took \(ms)ms")
            }
        }
        if let prefetched { notePolicy(prefetched.policy, of: pid) }
        let activationPolicy = policy(of: pid)
        guard
            Self.ownsObservation(
                hasObserver: observers[pid] != nil,
                pid: pid,
                activationPolicy: activationPolicy,
                isIgnored: shouldIgnoreApp(app)
            )
        else {
            // A read that met the exit files no policy either.
            let runs = processIdentity.runs(pid)
            // The observer goes here, so a terminate announced
            // without a pid would not find this app again (#4002).
            if !runs, observers[pid] != nil {
                retireExited(pid: pid)
            } else {
                detach(pid: pid, as: runs ? .unmanaged : .exited)
            }
            return true
        }
        // A fresh-launch app can refuse the app-level
        // notification adds and then sit silent forever (#675).
        // Every reconcile touchpoint retries the failed adds, so
        // an activation — or the adoption-heal sweep — restores
        // the event stream; the sweep cadence is the backoff.
        if let observer = observers[pid],
            observer.needsRegistrationRepair
        {
            observer.repairRegistration()
        }
        // A hidden app shows nothing on screen, yet AX keeps
        // listing its windows un-minimized at their last frames
        // — ⌘H, and what an Electron app does to itself when its
        // last window closes (`appIsHidden`, #913). Read as live, they
        // held their tiles until the app quit.
        //
        // Deliberately the one path that reaches the sweep
        // WITHOUT reading the window list — the off-main read
        // skips it for a hidden app (#2027) — where every abort
        // below returns before it. The reasons do not collide:
        // an abort holds a partial list, and sweeping one would
        // untrack whatever it never reached, while "hidden"
        // is a total answer about the app — no window of it is
        // up — so the empty `live` here is the finished reading
        // rather than an unfinished one.
        //
        // The sweep reports these as `.windowHidden`, not as
        // destroys: the windows were never closed, so neither
        // the public reason nor the close-return raise may say
        // they were (#913). The fold behind that event is a
        // non-minimized destroy exactly — a hidden window keeps
        // its Desktop and comes back to it, unlike one parked
        // in the Dock.
        //
        // Unhiding re-adopts through this same reconcile — see
        // the hide/unhide observers in `EventLoop+Apps`. The
        // backstops differ by direction, and only the unhide
        // one is the heal: `healSweep`'s gate opens on the
        // ON-SCREEN census, which by construction never names a
        // hidden app, so it cannot drop anything. What catches
        // a missed hide is `appActivated`'s reconcile of the
        // app just left, which a ⌘H always produces because
        // hiding moves the foreground.
        // A reading is one read old, and an unhide during it must
        // not drop what the unhide adopted: only the live seam
        // may say hidden (#1936).
        let hidden = prefetched?.hidden == false ? false : appIsHidden(pid)
        // An answer about the app: a later switch batch read
        // begun before this one stands down for it (#2347).
        if hidden || prefetched?.listRead != false {
            switchReads.noteApplied(
                pid,
                readAt: prefetched?.readStarted ?? .now
            )
        }
        guard !hidden else {
            reconcileTabsAndSweep(
                pid: pid,
                app: app,
                appeared: [],
                live: [],
                minimized: [],
                coalesceTabs: false,
                hidden: true
            )
            return true
        }
        // A list skipped for a hide is no answer about any window,
        // so an unhide during that read sweeps nothing (#2027).
        guard prefetched?.listRead != false else { return false }
        let isAccessory = Self.classifiesAsOverlay(
            pid: pid,
            activationPolicy: activationPolicy
        )
        // A prefetched read carries its listed windows' layers
        // (#1933). A live read takes them here for the apps whose
        // every window is judged by layer (#2531); the gate reads
        // any other window's itself.
        let prefetchedLayers = prefetched?.layers
        let layerOf: (WindowID) -> Int? =
            prefetchedLayers.map { layers in { layers[$0] } }
            ?? (FloatDetection.requiresWindowLayers(
                bundleID: app.bundleID,
                isAccessory: isAccessory
            ) ? FloatDetection.layerReader(pid: pid) : { _ in nil })
        // A queued boot step bounds this app's blocking AX work
        // and completes it after the pass (#803) — see
        // `openAppBudget`, which is inert for an OS-driven
        // reconcile even while a pass is open.
        // Every exit below returns BEFORE the sweep at the end:
        // that sweep derives destroys from `live`, and a
        // partially read list would untrack every window the
        // abort never reached.
        let budget = openAppBudget()
        let liveElements = prefetched?.elements ?? axWindows(pid)
        if activationPolicy == .regular
            || prefetched?.listsStandardWindow
                ?? liveElements.contains(where: Self.isStandardWindow)
        {
            guard !budget.isSpent else {
                deferBootWork(
                    pid: pid,
                    ref: app,
                    spentMs: budget.spentMs
                )
                return true
            }
            // A cold app may not answer the baseline EUI read at
            // attach time. Retry on later reconciles until one
            // succeeds, without taking another window snapshot.
            // Also the load-bearing half of the boot prefilter:
            // an app the scan skipped as windowless is warmed
            // here (StartupWarmupSkipTests, #662).
            warmAccessibilityTree(pid: pid)
        }
        var live: Set<WindowID> = []
        var minimized: Set<WindowID> = []
        // Tracked windows this pass lets go as ignored (#4082).
        var ignored: Set<WindowID> = []
        // Untracked live windows: their `track` is DEFERRED to the
        // sweep so a native-tab switch (a window appearing as its
        // sibling vanishes) coalesces into a re-key before either a
        // create or a destroy is emitted (#308).
        var appeared: [(element: AXUIElement, id: WindowID)] = []
        var listed: [(element: AXUIElement, id: WindowID)] = []
        for (index, element) in liveElements.enumerated() {
            // What the off-main read found, if it read this one.
            let read = prefetched?.window(at: index)
            guard !budget.isSpent else {
                deferBootWork(
                    pid: pid,
                    ref: app,
                    spentMs: budget.spentMs
                )
                return true
            }
            let resolved: WindowID? =
                if let read { read.id } else { resolveWindowID(element) }
            guard let id = resolved else { continue }
            // Minimized windows count as gone. Unlike windows
            // missing from the list entirely (other native
            // Space), they are flagged so state forgets their
            // space (see KiwiEvent.windowDestroyed).
            guard !(read?.minimized ?? AXHelper.isMinimized(element))
            else {
                minimized.insert(id)
                continue
            }
            // An ignored panel stays out of `live`: if the
            // startup scan mistracked it (its layer reads
            // wrong mid-launch), the sweep below untracks it.
            // A tracked window gets one reading of grace —
            // layers flicker during fullscreen transitions,
            // and untracking on a glitch leaks a spurious
            // destroy/create pair to subscribers.
            if shouldIgnore(
                element,
                id: read == nil ? nil : id,
                pid: pid,
                app: app,
                layer: read == nil ? layerOf(id) : layerOf(id) ?? 0,
                isAccessory: isAccessory,
                tracked: elements[pid]?[id] != nil,
                subrole: read?.subrole,
                titlebarButton: read?.titlebarButton
            ) {
                // App-wide user rules are stable config, not a
                // flickering window-server signal. Apply them
                // immediately; the one-reading grace below is
                // only for the layer-scoped classes (built-in
                // panels, accessory command bars #448).
                if shouldIgnoreApp(app) {
                    ignorePending.remove(id)
                    continue
                }
                if elements[pid]?[id] != nil,
                    !ignorePending.contains(id)
                {
                    // Nothing else may read this app again (#4082).
                    ignorePending.insert(id)
                    live.insert(id)
                    queueRemovalRecheck(pid: pid)
                } else {
                    ignored.insert(id)
                }
                continue
            }
            ignorePending.remove(id)
            live.insert(id)
            listed.append((element: element, id: id))
            if let known = elements[pid]?[id] {
                // The same window under a fresh AX element — a
                // carried sticky window's element dies as it
                // leaves the visible Space and is reborn on the
                // arriving one (#1145). Re-register the id, no
                // event: state never lost the window, and a
                // create here would re-fold it as new.
                if !CFEqual(known, element) {
                    elements[pid]?[id] = element
                    observers[pid]?.observe(window: element)
                }
                // Keep every tracked window's frame current so a
                // later switch matches against its real on-screen
                // frame (the vanished side of a tab switch may be a
                // window that had no tab group of its own — #308).
                if let tracked = read?.tracked,
                    let mark = prefetched?.writesAtRead
                {
                    // A value a main-actor read wrote during the
                    // flight is fresher: it stands.
                    if !offMain.wroteFresh(.detection, of: id, since: mark) {
                        recheckFloat(
                            id: id,
                            pid: pid,
                            app: app,
                            reading: tracked
                        )
                    }
                    if !offMain.wroteFresh(.frame, of: id, since: mark) {
                        trackedFrames[id] = tracked.frame
                    }
                } else {
                    recheckFloat(element, id: id, pid: pid, app: app)
                    trackedFrames[id] = AXHelper.frame(of: element)
                    offMain.noteFreshWrite(id, [.frame])
                }
            } else {
                appeared.append((element: element, id: id))
            }
        }
        // Also suppress coalescing briefly after a native-Space
        // change, covering targeted reconciles that race the bulk
        // `reconcileAll` (#308 review).
        let recentSpaceSwitch = isWithinSpaceSwitchGrace()
        if let prefetched {
            prefetched.excuseFlight(
                tracked: Set(elements[pid]?.keys ?? [:].keys),
                live: &live,
                appeared: &appeared
            )
        }
        // A shadow's record dies with its host, ahead of the sweep
        // that would answer from it (#1785); the population is
        // what the app LISTS, a minimized host included.
        shadows.prune(pid: pid, listed: live.union(minimized))
        reconcileTabsAndSweep(
            pid: pid,
            app: app,
            appeared: appeared,
            live: live,
            minimized: minimized,
            ignored: ignored,
            coalesceTabs: coalesceTabs && !recentSpaceSwitch,
            arrivals: adoptableArrivals(
                prefetched,
                pid: pid,
                appeared: appeared
            )
        )
        // Past the sweep, so a spent budget here abandons nothing
        // of the list; the app is completed after the pass (#803).
        if !retireShadows(
            pid: pid,
            listed: listed,
            budget: budget,
            read: prefetched?.traits ?? [:]
        ) {
            deferBootWork(pid: pid, ref: app, spentMs: budget.spentMs)
        }
        return true
    }
}
