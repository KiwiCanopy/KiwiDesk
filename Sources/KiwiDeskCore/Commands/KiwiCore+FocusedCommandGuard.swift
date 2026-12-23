import Foundation

extension KiwiCore {
    /// Fail-closed preflight for implicit-focused commands (#292).
    /// Returns a failed `CommandResponse` — blocking the command —
    /// when the command acts on the focused window but the OS
    /// foreground is not that managed window. Returns `nil`
    /// (allow) otherwise. The one mutation it may make: a fresh
    /// wake heal (#1130) re-seeds state focus from the frontmost.
    ///
    /// The guard is inert until `frontmostPIDProvider` is wired
    /// (`start()` installs it; unit tests leave it `nil`), so it
    /// never touches config setters, `focus_space`, spawns, profile
    /// ops, reads, or explicit-id App Bar actions — only the
    /// commands `FocusedCommandPolicy` classifies as focused, and
    /// of those only a call that names no window (#1518).
    /// `explain_window` is the one read among them: it must not
    /// explain a stale focus anchor (#1685).
    ///
    /// Foreground ownership requires ALL of:
    /// 1. `focusedWindow` (the focus ANCHOR, `focusedWindowID`, so a
    ///    frontmost tiled-sticky traveler is recognized, not the
    ///    stale local slot) resolves to a tracked window;
    /// 2. the OS frontmost app shares that window's pid;
    /// 3. the event loop still observes that pid;
    /// 4. no ignored panel is latched for that pid.
    ///
    /// Any nil/mismatch fails closed. KiwiDesk's own raise in
    /// flight lets the verbs `FocusedCommandPolicy.raiseFlightExempt`
    /// names through (`ownRaiseInFlight`, #1812); every other verb
    /// waits until the OS frontmost pid actually matches.
    func focusedCommandDenial(
        for command: String,
        _ args: [JSONValue]
    ) -> CommandResponse? {
        guard let frontmostPID = frontmostPIDProvider,
            impliesFocus(command, args)
        else { return nil }
        // Sampled ONCE, before the guard: the log below must
        // print the pid that actually denied, not a re-sample
        // that may have changed in exactly the racy activation
        // window this seam diagnoses.
        let front = frontmostPID()
        if foregroundOwned(front: front) { return nil }
        if command == "focus", focusHopsOffEmptySpace(args, front: front) {
            return nil
        }
        // A filled pocket is the press's target, not the focus
        // (#2446): only pocketing the focused window owns one, as
        // with every pocket window on a hidden Desktop (#4233).
        if command == "pocket", !shownGeneralPocket.isEmpty {
            return nil
        }
        // The wake heal (#1130), one-shot and time-bounded: the
        // wake payment's activation can be refused, so re-seed
        // from the real frontmost (a blocking AX read, paid at
        // most once per arm) and re-ask before failing the press.
        if consumeWakeFocusHeal(), reseedFromFrontmostForHeal() {
            if foregroundOwned(front: front) {
                onLog(
                    "wake focus heal: reseeded from frontmost, "
                        + "allowed \(command)"
                )
                return nil
            }
        }
        if ownRaiseInFlight(command, front: front) {
            onLog(
                "preflight (#292): allowed \(command) — own raise "
                    + "toward the anchor in flight (#1812)"
            )
            return nil
        }
        // `execute` logs the refusal (#4003); this line adds
        // which clause denied, the anchor and the reason — the
        // anchor/frontmost divergence is usually a dropped
        // cooperative activate (#463).
        let denial = denialSentences(
            focused: focusedWindow,
            front: front
        )
        onLog(
            "preflight (#292): denied \(command) — anchor "
                + "\(denial.anchor), \(denial.reason)"
        )
        return .fail(denial.error)
    }

    /// The #292 ownership clauses in one place, so the wake heal
    /// (#1130) re-asks the same question after its reseed.
    private func foregroundOwned(front: pid_t?) -> Bool {
        guard let focused = focusedWindow, let front else {
            return false
        }
        return owns(front: front, pid: focused.pid)
            && anchorManaged(focused)
    }

    /// A focus key on an empty Space acts on no window, so it owns
    /// no foreground: it passes where `emptySpaceHop` lands it on
    /// another screen (#2493) and no ignored panel is latched in
    /// front. Every other empty-Space press keeps #1336's sentence.
    private func focusHopsOffEmptySpace(
        _ args: [JSONValue],
        front: pid_t?
    ) -> Bool {
        guard focusedWindow == nil,
            let raw = args.first?.stringValue,
            let direction = Direction(rawValue: raw),
            let space = activeSpace,
            state.effectiveMembers(of: space).isEmpty,
            front.map({ ignoredPanel.active.contains($0) }) != true
        else { return false }
        return emptySpaceHop(space, in: direction, wrap: nil) != nil
    }

    /// The clauses that do not read the frontmost app: the loop
    /// observes the anchor's app and no ignored panel is latched.
    private func anchorManaged(_ focused: ManagedWindow) -> Bool {
        eventLoop.observes(pid: focused.pid)
            && !ignoredPanel.active.contains(focused.pid)
    }

    /// Whether `command` may run with only the frontmost clause
    /// failing (#1812): the verb is exempt, the anchor is the
    /// target of our raise in flight, and the managed app that
    /// raise LEFT is in front with no activation or press since —
    /// so a switch the user made is #292's refusal, never ours to
    /// override.
    private func ownRaiseInFlight(
        _ command: String,
        front: pid_t?
    ) -> Bool {
        guard FocusedCommandPolicy.raiseFlightExempt.contains(command),
            let focused = focusedWindow,
            let front,
            let flight = raiseFlight,
            anchorManaged(focused),
            raiseFlightLive(flight, toward: focused.id),
            !pressedSince(flight),
            owns(front: front, pid: flight.leftPID),
            !ignoredPanel.active.contains(front)
        else { return false }
        return Set(state.windows.all.map(\.pid)).contains {
            owns(front: flight.leftPID, pid: $0)
        }
    }

    /// A flight's raise is in flight as long as its echo is
    /// believed ours (#887).
    private func raiseFlightLive(
        _ flight: RaiseFlight,
        toward id: WindowID
    ) -> Bool {
        flight.inFlight(
            toward: id,
            pending: pendingFocusRaise,
            now: wallClock(),
            bound: Self.selfRaiseEchoWindow
        )
    }

    /// Whether the user clicked since the `focus` press, mid-pan
    /// included — a click is their choice, never ours to
    /// override (#1161's escape).
    private func pressedSince(_ flight: RaiseFlight) -> Bool {
        guard let click = lastLeftClick else { return false }
        return click.at > flight.issuedAt
    }

    /// Ends the flight at any app activation: the raise landed,
    /// or the user switched apps — either way the preflight's
    /// own clauses answer from here.
    func endRaiseFlight() {
        raiseFlight = nil
    }

    /// The `focus` verb: navigates, and records the raise it
    /// started with the app in front as the press ran — the app
    /// the raise leaves. The target is the anchor; a press that
    /// moved nothing records nothing.
    func focusRecordingFlight(_ args: [JSONValue]) -> CommandResponse {
        let front = frontmostPIDProvider?()
        let before = focusedWindowID
        let response = navigate(args, swapping: false)
        recordRaiseFlight(from: front, before: before)
        return response
    }

    /// `focus_window`'s flight (#2492, owner ruling 2026-10-20): a
    /// fresh act naming its window, so `front` — read before its
    /// focus ran — is the app the raise leaves.
    func focusWindowRecordingFlight(
        _ args: [JSONValue]
    ) -> CommandResponse {
        let front = frontmostPIDProvider?()
        let before = focusedWindowID
        let response = focusWindowCommand(args)
        recordRaiseFlight(from: front, before: before)
        return response
    }

    /// Hover focus's flight (#1869): a fresh user act like the
    /// verb, so `front` — read before its focus ran — is the app
    /// the raise leaves.
    func hoverRecordingFlight(
        from front: pid_t?,
        before: WindowID?
    ) {
        recordRaiseFlight(from: front, before: before)
    }

    /// The one flight writer, its target the anchor; a focus that
    /// moved nothing records nothing.
    private func recordRaiseFlight(
        from front: pid_t?,
        before: WindowID?
    ) {
        let after = focusedWindowID
        guard let front, let after, after != before else { return }
        raiseFlight = RaiseFlight(
            target: after,
            leftPID: front,
            issuedAt: wallClock()
        )
    }

    /// Whether the frontmost process is `pid`'s app — the
    /// loop's one reading of an announced pid (#1785).
    func owns(front: pid_t, pid: pid_t) -> Bool {
        eventLoop.names(front, appOf: pid)
    }

    /// Whether the one frontmost reading is `pid`'s app.
    func frontmostOwns(pid: pid_t) -> Bool {
        frontmostPIDProvider?().map { owns(front: $0, pid: pid) }
            ?? false
    }

    /// The denied clause, said twice from ONE reading — the
    /// log's `reason` and the response's `error`. An anchor
    /// missing because the ACTIVE Space is empty is the one
    /// clause whose error names the Space instead (#1336);
    /// every other clause says its own.
    private func denialSentences(
        focused: ManagedWindow?,
        front: pid_t?
    ) -> (anchor: String, reason: String, error: String) {
        let anchor =
            focused.map { "window \($0.id.raw) pid \($0.pid)" }
            ?? "none"
        let reason: String
        let error: String
        if let focused, let front {
            if !owns(front: front, pid: focused.pid) {
                reason = "frontmost pid \(front) is another app"
                error = "another app is in front of the focused window"
            } else if !eventLoop.observes(pid: focused.pid) {
                reason = "pid unobserved"
                error = "KiwiDesk is not tracking the focused window's app"
            } else {
                reason = "ignored panel latched"
                error = "a panel KiwiDesk ignores is in front"
            }
        } else if focused == nil {
            if let empty = emptyActiveSpaceRefusal() {
                return (anchor, "no focus anchor — \(empty)", empty)
            }
            reason = "no focus anchor"
            error = "no window is focused"
        } else {
            reason = "foreground unknown"
            error = "the frontmost app is unknown"
        }
        return (anchor, reason, error)
    }

    /// The refusal for a focus anchor missing because the active
    /// Space holds nothing (#1336), or nil when it is not empty —
    /// members none of which is focused say none is focused.
    /// Names the window a sibling Space on the SAME screen marks
    /// focused and the `focus_space` that brings it under the
    /// verb: `lastFocused`'s Space where it is among them, else
    /// the first in Space order. Same screen is the assigned
    /// display compared raw (the `FocusDistrust` reading), so an
    /// unassigned Space pairs only with unassigned ones and a
    /// Space on another screen is never named.
    func emptyActiveSpaceRefusal() -> String? {
        guard let active = activeSpace,
            state.effectiveMembers(of: active).isEmpty
        else { return nil }
        let sentence = "the active Space \(active.id.raw) is empty"
        let display = state.workspaces.display(of: active.id)
        typealias Marked = (window: ManagedWindow, space: SpaceID)
        let marked = state.workspaces.allSpaces
            .filter {
                $0.id != active.id
                    && state.workspaces.display(of: $0.id) == display
            }
            .compactMap { space -> Marked? in
                guard let focused = space.focused,
                    let window = state.windows[focused]
                else { return nil }
                return (window, space.id)
            }
        let last = state.workspaces.lastFocused
        guard
            let hit = marked.first(where: { $0.window.id == last })
                ?? marked.first
        else { return sentence }
        return sentence
            + "; the focused window (\(hit.window.appName)) is in "
            + "Space \(hit.space.raw) — focus_space \(hit.space.raw) "
            + "first"
    }
}
