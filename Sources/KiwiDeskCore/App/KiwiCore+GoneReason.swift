import Foundation

/// The gone reason a `.windowDestroyed` reports (#40), decided
/// on the compositor's word since #1146, a follow's own departure
/// (#3052) and an app's quit (#4002) excepted: a window the
/// WindowServer still hosts on a Desktop nobody shows is
/// `vanished`, one it hosts nowhere is `closed`. The #40 timer
/// read the PREVIOUS switch for a fast app's departure (#1207's
/// trace) and stays only where SkyLight cannot answer.
extension KiwiCore {
    /// The hide arm: the same forgetting as a destroy, since the id
    /// can be reused whether the window closed or its app hid, and
    /// `.hidden` rather than the timing classifier, a hide being
    /// explicit like a minimize (#913).
    func handleWindowHidden(
        _ id: WindowID,
        pid: pid_t?,
        effects: AppliedEffects
    ) {
        forgetGoneWindow(id, pid: pid)
        crash.noteDeparture(closed: false)  // #1385
        // Its app may quit while another Desktop shows (#4236).
        // Read first: the write holds `state` open.
        let desktop = effects.removedWindow?.space.flatMap(sizesDesktop(of:))
        state.departedOwners[id]?.desktop = desktop
        emitWindowDestroyed(
            id,
            app: effects.removedWindow?.app,
            bundleID: effects.removedWindow?.bundleID,
            space: effects.removedWindow?.space,
            reason: .hidden
        )
    }

    /// The destroy arm's tail: classify, file an away entry for
    /// a `vanished` window, and emit. Returns the reason, which
    /// the close-return stand-down reads (#1345).
    func handleWindowGone(
        _ id: WindowID,
        wasMinimized: Bool,
        effects: AppliedEffects
    ) -> WindowGoneReason {
        // An explicit Desktop-move target is paid HERE, at the
        // departure the fold just recorded (#1150): the name
        // replaces the remembered Space, and the arrival's
        // ordinary rule lands the window in it.
        let crossingBase = pendingSpace.crossingBase(of: id)
        var crossing: SpaceID?
        if let space = pendingSpace.claim(id),
            state.redirectDeparture(of: id, to: space)
        {
            crossing = crossingBase == nil ? nil : space
            // Created at the claim, and only for a departure
            // the redirect took: the arrival's
            // `livingRememberedSpace` needs it to exist, and an
            // expired name or a minimize must leave nothing.
            ensureCommandSpace(space, layout: nil)
            onLog(
                "move_to_desktop: w\(id.raw) departed — filed "
                    + "under space \(space.raw)"
            )
        }
        let spaces = desktopMemory.topology.allSpaces()
        // A quit closes the window for good, though the compositor can
        // still host it or a switch just ran (#4002).
        let presence =
            quitsNow(effects.removedWindow?.pid)
            ? .gone
            : eagerDeparturePresence(
                of: id,
                read: gonePresence(of: id, spaces: spaces)
            )
        let reason = WindowGoneReason.classify(
            wasMinimized: wasMinimized,
            presence: presence
        )
        // A logout's burst of closes is told from this verdict
        // (#1385, `LogoutRollback`).
        crash.noteDeparture(closed: reason == .closed)
        var desktop: Int?
        if case .hosted(let space, true) = presence, !wasMinimized {
            // The eyeball's question (#1146): a fast app folding
            // before the pointer moved would land here.
            onLog(
                "gone: w\(id.raw) still hosted on shown space "
                    + "\(space) — closed"
            )
        }
        // A close makes the departure fold's break hand-off
        // permanent (#1387); a vanish or a hide keeps it revocable.
        if reason.endsWindowRecords {
            state.promoteHandedSuccessor(of: id)
            // The departure's provenance, read at the return
            // (#1414): a re-shown window takes the focus.
            state.rememberClosedDeparture(id)
            // A close ends the re-float memory (#1675) and a Tile
            // over a rule (#2975), and files the hand float and the
            // sticky scope for a reopen (#3846); a vanish or a hide
            // comes back under the same id and keeps them all.
            state.endWindowRecords(of: id)
            state.focusRecency[id] = nil
            // Closing the window empties its slot (#2446).
            let left = state.pocketSlot(of: id)?.place
            state.emptyPocket(id)
            forgetBspSplits(of: id)  // its BSP splits (#3672)
            endSizesLeft(  // #4236
                by: id,
                from: effects.removedWindow?.space,
                pocketedFrom: left
            )
            // Quit while its Desktop is away, it joins no ledger a
            // prune would end these debts from (#4002).
            if quitsNow(effects.removedWindow?.pid) {
                retireAwayDebts(of: id)
            }
        }
        if reason == .vanished,
            case .hosted(let space, _) = presence
        {
            desktop = NativeSpaces.number(of: space, in: spaces)
            recordAwayWindow(
                id,
                removed: effects.removedWindow,
                nativeSpace: space
            )
            // What Jump raises it by on a full-screen Space (#2939),
            // and a move's frame write goes through (#3048).
            eventLoop.awayElements.keep(
                id,
                away: Set(state.awayWindows.keys)
            )
            if let crossing, let crossingBase {
                writeCrossingFrame(id, from: crossingBase, to: crossing) {
                    _ in
                }
            }
        }
        if reason == .minimized {
            let left = effects.removedWindow?.space
                .flatMap(sizesDesktop(of:))  // #4236
            state.departedOwners[id]?.desktop = left
        }
        if reason == .vanished {
            recordUnledgeredOwner(id, removed: effects.removedWindow)
        }
        emitWindowDestroyed(
            id,
            app: effects.removedWindow?.app,
            bundleID: effects.removedWindow?.bundleID,
            space: effects.removedWindow?.space,
            reason: reason,
            desktop: desktop
        )
        return reason
    }

    /// Whether `pid`'s app is the one quitting, its windows closing
    /// in this span (`EventLoop.exitInFlight`, #4002).
    func quitsNow(_ pid: pid_t?) -> Bool {
        pid != nil && pid == eventLoop.exitInFlight
    }

    /// A follow's eager departure takes the verb's word over the
    /// compositor's: its switch is already dispatched, so the read can
    /// find the target shown and call the move a close (#3052). No
    /// answer stays no answer, since a ledger entry needs a census.
    private func eagerDeparturePresence(
        of id: WindowID,
        read: GonePresence
    ) -> GonePresence {
        guard let departure = eventLoop.eagerDepartureInFlight,
            departure.window == id
        else { return read }
        if case .unknown = read { return read }
        return .hosted(space: departure.host, shown: false)
    }

    /// The frame an arrival's screen is judged on (#1010). A departed
    /// window's is the WindowServer's with more than one screen: its
    /// app's AX frame can read the screen it left for a beat after a
    /// move across screens (#3052). One synchronous read per such
    /// arrival; the gate mirrors `arrivalScreenHome`'s.
    func arrivalFrame(of window: ManagedWindow) -> CGRect {
        guard case .departed = state.rememberedSpaces[window.id],
            state.workspaces.allDisplays.count > 1
        else { return window.frame }
        return windowServer.readWindowBounds(window.id) ?? window.frame
    }

    /// Whether a removal is the window LEAVING WITH ITS DESKTOP
    /// (#1345): `vanished` — hosted on a Desktop nobody shows —
    /// and not a move verb's own departure, recorded by the verb
    /// and claimed here. A swipe's removals are exactly these,
    /// and macOS picks the focus on the Desktop it shows, so the
    /// close-return raise stands down for them the way it does
    /// for a hide (#913). On a host without the compositor read,
    /// `vanished` is the #40 timer's word inside the switch
    /// settle — accepted: that host runs no Desktop machinery.
    func departedWithDesktop(
        _ event: KiwiEvent,
        reason: WindowGoneReason?,
        now: Date = Date()
    ) -> Bool {
        guard let id = event.goneWindowID else { return false }
        let moved = desktopMoveDeparting(id, now: now)
        desktopMoveDepartures[id] = nil
        return reason == .vanished && !moved
    }

    /// Whether a removal is a move verb's departure of a window that
    /// was not the focus anchor as its vanish folded (#2888): it was
    /// named beside the focus, or the focus moved on ahead of a slow
    /// destroy, so nothing is owed a hand-off. Asked at the vanish,
    /// since an earlier window of a
    /// burst can hand the window the focus after its verb ran, and
    /// ahead of `departedWithDesktop`, which claims the record.
    func movedWithoutFocus(
        _ event: KiwiEvent,
        reason: WindowGoneReason?,
        anchorBeforeFold: WindowID?,
        now: Date = Date()
    ) -> Bool {
        guard reason == .vanished, let id = event.goneWindowID,
            id != anchorBeforeFold
        else { return false }
        return desktopMoveDeparting(id, now: now)
    }

    /// Whether a move verb recorded `id`'s departure recently enough
    /// to be the one happening now.
    func desktopMoveDeparting(_ id: WindowID, now: Date) -> Bool {
        desktopMoveDepartures[id].map {
            now.timeIntervalSince($0) < Self.desktopMoveDepartureWindow
        } ?? false
    }

    /// How long a move verb's departure record may wait for its
    /// vanish: past a slow app's destroy (Electron's trailed the
    /// swipe by up to ~3 s on device, 2026-09-08), and the verb's
    /// bridge write is PERFORMED, not applied (os-private-apis-bridge.md),
    /// so a record whose vanish never comes must expire rather
    /// than name the window's next swipe departure as the verb's.
    static let desktopMoveDepartureWindow: TimeInterval = 10

    /// A move verb's own departure (#1345): the vanish that
    /// follows is the verb's hand-off, never a swipe's. Recorded
    /// per window and claimed at the vanish, so a slow app's
    /// destroy seconds later still reads as the verb's. Only
    /// where a vanish is coming: a target its screen already
    /// shows moves the window in view, and a record nothing
    /// claims would name the window's NEXT vanish — a swipe's —
    /// as the verb's.
    func recordDesktopMoveDeparture(
        _ id: WindowID,
        targetIsCurrent: Bool,
        now: Date = Date()
    ) {
        guard !targetIsCurrent else { return }
        desktopMoveDepartures[id] = now
    }

    /// The compositor hosts `id` on a native fullscreen Space —
    /// the removal gate's fullscreen ENTER arm, read through
    /// `EventLoop.fullscreenSpaceHosts` (#1272). The classifier's
    /// own answer (`gonePresence`) against ONE topology reading;
    /// a Space that reading does not list is a user one, so an
    /// unreadable host never refuses a removal. Priced per
    /// vanished window: the two reads `handleWindowGone` pays a
    /// moment later anyway.
    func windowIsOnFullscreenSpace(_ id: WindowID) -> Bool {
        let spaces = desktopMemory.topology.allSpaces()
        let presence = gonePresence(of: id, spaces: spaces)
        guard case .hosted(let space, _) = presence else { return false }
        return !NativeSpaces.isUserSpace(space, in: spaces)
    }

    /// The compositor hosts `id` on no Space — the fullscreen
    /// arm's first beat (`EventLoop.compositorHostsNowhere`,
    /// #2935). An unavailable read says nothing, and a window
    /// adopted with no title-bar button enters no fullscreen:
    /// AppKit's placeholder for the beat is one.
    func windowIsHostedNowhere(_ id: WindowID) -> Bool {
        guard state.windows[id]?.hasTitlebarButton != false,
            case .gone = desktopMemory.readWindowSpace(id)
        else { return false }
        return true
    }

    /// The compositor's answer for a window that just left the
    /// AX list. `spaces` is the caller's one topology reading
    /// (profiles-desktops.md). A Space the topology does not list reads
    /// as unshown: the ledger's next census corrects a wrong
    /// `vanished`, while a wrong `closed` is never corrected.
    func gonePresence(
        of id: WindowID,
        spaces: [NativeSpace]
    ) -> GonePresence {
        let unknown = GonePresence.unknown(
            sinceDesktopSwitch: Date()
                .timeIntervalSince(lastDesktopSwitch)
        )
        guard !spaces.isEmpty else { return unknown }
        switch desktopMemory.readWindowSpace(id) {
        case .unavailable:
            return unknown
        case .gone:
            return .gone
        case .hosted(let space):
            let shown = spaces.contains {
                $0.id == space && $0.isCurrent
            }
            return .hosted(space: space, shown: shown)
        }
    }
}
