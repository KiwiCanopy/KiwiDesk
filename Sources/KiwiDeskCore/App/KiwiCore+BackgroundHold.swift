import Foundation

/// The hand-back an `open_in_background` owes (#3141 ▸ Ruling): an
/// app opened behind the focus that takes it anyway gives it back
/// once, by command, so the hand-back reports as intended (#1281).
/// Two doors share each app's one claim, since either can come
/// first: the app's activation, which fires before its first window
/// is adopted (#1599 measured the heal 0.6–6.3 s late), and the
/// focus report of a window already tracked. The activation's own
/// report, read after it, is handed back with it (`echoGrace`). A
/// second take is the app's: its windows leave the #1161 ledger,
/// so no placement bounce re-asserts against it.
extension KiwiCore {
    /// The `handleWindowFocused` door: a report moving the focus off
    /// another app's window onto a held app's, or the echo of an
    /// activation handed back. A click on the window is the user's
    /// choice and spends the hold unpaid. True where it handed back.
    func handBackBackgroundFocus(
        _ id: WindowID,
        before: WindowID?,
        now: Date
    ) -> Bool {
        guard let app = state.windows[id]?.appRef.listKey else {
            return false
        }
        // A click on the app's window takes it, whatever the hold.
        let clicked = recentClickReached(id, now: now)
        if clicked { launchFollow.liftQuietSpace(app) }  // #3152
        // A window macOS reported since keeps the key (#3857).
        guard let before, before != id,
            case let target = restoreTarget(before, undoing: id),
            let left = state.windows[target]?.appRef.listKey, left != app,
            launchFollow.holds.echoes(app, at: now)
                || launchFollow.holds.claim(app, at: now)
        else { return false }
        guard !clicked, handBack(to: target, from: app, leaving: id)
        else {
            onLog("open_in_background: w\(id.raw) keeps the focus")
            return false
        }
        return true
    }

    /// The `noteAppActivation` door: a held app coming forward while
    /// another app's window holds the focus, handed back to the
    /// window macOS reported last. A click within
    /// `pressGrace` that landed in neither the focused window nor the
    /// one handed back to (the Dock, the app's own window) or a raise
    /// of ours is a choice of the app,
    /// and spends the hold unpaid.
    func handBackBackgroundActivation(
        _ activation: AppActivation,
        now: Date
    ) {
        guard let app = activation.bundleID?.lowercased() else { return }
        launchFollow.holds.noteActivation(app)
        let focus = focusedWindowID
        let key = newerKey
        let clicked =
            lastLeftClick.map {
                now.timeIntervalSince($0.at) < LaunchFollowIntent.pressGrace
                    && $0.reached != focus
                    && (key == nil || $0.reached != key)
            } ?? false
        let ours = state.windows.all.contains {
            $0.appRef.listKey == app && freshSelfRaise($0.id, now: now)
        }
        // The user took the app, whatever the hold (#3152).
        if clicked || ours { launchFollow.liftQuietSpace(app) }
        guard let focus, launchFollow.holds.opened[app] != nil,
            case let target = restoreTarget(focus),
            let left = state.windows[target]?.appRef.listKey, left != app,
            launchFollow.holds.claim(app, at: now)
        else { return }
        guard !clicked, !ours,
            handBack(to: target, from: app, leaving: nil)
        else {
            onLog("open_in_background: \(app) keeps the focus")
            return
        }
        // The activation's own focus read is asked after this.
        launchFollow.holds.markHandedBack(app, at: now)
    }

    /// Focuses `target` again off `app`, and drops the app's windows
    /// from the #1161 ledger so its next take is honored.
    private func handBack(
        to target: WindowID,
        from app: String,
        leaving: WindowID?
    ) -> Bool {
        guard
            focusWindow(
                target,
                refocusRetile: false,
                warp: false,
                leaving: leaving
            )
        else { return false }
        for window in state.windows.all where window.appRef.listKey == app {
            tiler.placements.forget(window.id)
        }
        onLog(
            "open_in_background: \(app) took the focus — handed back "
                + "to w\(target.raw)"
        )
        return true
    }
}
