import Foundation

/// Jump to window's state on the core (#1875): the focus a Move
/// here owes the window it moved, and the WindowServer reading
/// the list drops a stale minimize record by.
///
/// The focus is owed only where a move was DISPATCHED for that
/// window — an un-minimize, a Desktop move followed onto a
/// shown Desktop — so its arrival is certain; it is paid at
/// that arrival with a plain focus, never a Space switch, and
/// only while the Space it was owed for is still the active
/// one. A Move here that lands
/// elsewhere (an un-minimized window taking its app rule) is
/// filed into that Space at the payment, so nothing is filed
/// ahead of an arrival that may never come, even where the focus
/// then stands down (#2883). It must neither pay as a Space switch
/// nor hold the Desktop return down (#1207).
/// A window that never arrives needs no retire:
/// the debt is judged by its age when it is taken.
@MainActor
final class JumpState {
    /// One owed focus: the window, the Space it was moved into,
    /// and when — on the wall clock for the press check and the
    /// bound, on the continuous clock for the commanded focus.
    struct Owed: Equatable {
        var window: WindowID
        let space: SpaceID
        let at: Date
        let commandedAt: ContinuousClock.Instant
        /// Move here: file the window into `space` if it lands
        /// anywhere else; a Jump's focus only stands down there.
        let relocates: Bool
        /// A followed Desktop move onto a shown Desktop (#2770).
        let hopped: Bool
        /// A KiwiHub swap's partner (#2884): it minimizes in the
        /// arrival's place, only once the arrival is filed beside
        /// it, and the arrival is seated only once the minimize was
        /// written. An absent partner trades nothing.
        var minimizes: WindowID?
    }

    private(set) var owed: Owed?

    /// A hidden app's Move here (#1513): its windows are not
    /// tracked until the unhide brings them back, so the debt is
    /// the app's, paid by its first honored focus report.
    struct OwedApp: Equatable {
        let pid: pid_t
        let space: SpaceID
        let at: Date
        let commandedAt: ContinuousClock.Instant
        /// `move_here`'s title text: the window moves only if its
        /// title contains it.
        let matching: String?
        /// The Desktops as the press found them: a window on none
        /// that a screen showed then stays (#4233). Empty where no
        /// reading answered.
        let desktops: [NativeSpace]
    }

    private(set) var owedApp: OwedApp?

    func oweApp(
        _ pid: pid_t,
        in space: SpaceID,
        at now: Date,
        matching text: String?,
        desktops: [NativeSpace] = []
    ) {
        owedApp = OwedApp(
            pid: pid,
            space: space,
            at: now,
            commandedAt: .now,
            matching: text,
            desktops: desktops
        )
    }

    /// Ends the app's debt at its first honored report, paid or not.
    func takeApp(_ pid: pid_t) -> OwedApp? {
        guard let owedApp, owedApp.pid == pid else { return nil }
        self.owedApp = nil
        return owedApp
    }

    /// Every layer-0 window id on any Desktop, nil where no
    /// reading answers (the list then keeps every record). Pinned
    /// by `makeTestCore`.
    var knownWindows: () -> Set<WindowID>? = {
        JumpState.known(AXHelper.allNormalWindowOwners())
    }

    /// The reading's ids, nil for an empty one: a failed read
    /// answers empty, and "no window at all" keeps every record.
    nonisolated static func known(
        _ owners: [WindowID: pid_t]
    ) -> Set<WindowID>? {
        owners.isEmpty ? nil : Set(owners.keys)
    }

    func owe(
        _ window: WindowID,
        in space: SpaceID,
        at now: Date,
        relocates: Bool,
        hopped: Bool = false,
        minimizes: WindowID? = nil
    ) {
        owed = Owed(
            window: window,
            space: space,
            at: now,
            commandedAt: .now,
            relocates: relocates,
            hopped: hopped,
            minimizes: minimizes
        )
    }

    /// Ends the debt for `window`, paid or not — its arrival is
    /// the one moment it can be paid.
    func take(arrived window: WindowID) -> Owed? {
        guard let owed, owed.window == window else { return nil }
        self.owed = nil
        return owed
    }

    /// A window that can never arrive retires its debt.
    func retire(_ id: WindowID) {
        if owed?.window == id { owed = nil }
    }

    /// Follows a native-tab re-key (#308).
    func rekey(old: WindowID, new: WindowID) {
        guard let current = owed else { return }
        owed = Owed(
            window: current.window == old ? new : current.window,
            space: current.space,
            at: current.at,
            commandedAt: current.commandedAt,
            relocates: current.relocates,
            hopped: current.hopped,
            minimizes: current.minimizes == old ? new : current.minimizes
        )
    }

    /// `KiwiCore.onDesktopsRead`'s store.
    var onDesktopsRead: @MainActor () -> Void = {}

    /// `KiwiCore.onRetile`'s store.
    var onRetile: @MainActor () -> Void = {}

    /// `KiwiCore.onTitleChange`'s store.
    var onTitleChange: @MainActor () -> Void = {}

    /// `KiwiCore.onWindowResize`'s store.
    var onWindowResize: @MainActor () -> Void = {}

    /// Runs a minimized swap's second half after the arrival's own
    /// arm (#2884). Pinned by `makeTestCore` to run at once.
    var afterArrival: (@escaping @MainActor () -> Void) -> Void = {
        work in
        DispatchQueue.main.async { MainActor.assumeIsolated(work) }
    }
}

extension KiwiCore {
    /// Pays Move here's two debts at the window's arrival (#1875),
    /// in the `.windowCreated` arm beside the follow's payment.
    /// The filing is the move the user asked for and is paid
    /// whatever was pressed, focused or switched since (#2883);
    /// only the focus stands down: off the Space it was owed for,
    /// or after a press or a commanded focus since. Past the
    /// follow's bound nothing is paid.
    /// `effects` names the key ahead of the arrival fold, whose own
    /// grant may have moved it already (#3850).
    func payMoveHereFocus(
        arrived window: WindowID,
        effects: AppliedEffects
    ) {
        guard let owed = jump.take(arrived: window) else { return }
        let age = wallClock().timeIntervalSince(owed.at)
        guard age < FollowFocusIntent.drainWindow else {
            onLog(
                "move here: w\(window.raw) arrived past its bound — "
                    + "nothing filed, focus stood down"
            )
            return
        }
        fileMoveHere(window, owed)
        // The trade is the filing, paid whatever the focus does,
        // after it (#2884).
        defer {
            if let holder = owed.minimizes {
                jump.afterArrival { [weak self] in
                    self?.tradeMinimized(
                        window,
                        for: holder,
                        in: owed.space
                    )
                }
            }
        }
        let pressed = launchFollow.pressed(within: age)
        let commanded =
            eventLoop.lastCommandedFocus.map { $0 > owed.commandedAt }
            ?? false
        guard state.workspaces.activeSpace == owed.space,
            state.workspaces.space(of: window) == owed.space,
            !pressed, !commanded
        else {
            onLog("move here: w\(window.raw) arrived — focus stood down")
            return
        }
        focusWindow(
            window,
            refocusRetile: false,
            warp: true,
            leaving: effects.keyBefore
        )
        onLog("move here: focus handed to w\(window.raw)")
    }

    /// Move here's filing: a landing elsewhere files into the owed
    /// Space (a hidden one parks it) past the sticky gate, and a
    /// hopped float that landed there is placed on its new screen.
    /// Both need the Space still to exist.
    private func fileMoveHere(_ window: WindowID, _ owed: JumpState.Owed) {
        guard let landed = state.workspaces.space(of: window),
            state.workspaces[owed.space] != nil
        else { return }
        if landed != owed.space {
            guard owed.relocates,
                stickyMoveBlock(window, to: owed.space) == nil
            else { return }
            fileMembership(window, into: owed.space, from: landed)
        } else if owed.hopped, reanchorFloat(window, to: owed.space) {
            // A moved float may report its pre-move frame (#2770).
            onLog("move here: w\(window.raw) placed on its new screen")
        }
    }

    /// Seats `window` in its partner's slot while the partner is
    /// still a member of `space`; the caller lays it out.
    func seat(
        _ window: WindowID,
        in space: SpaceID,
        holder: WindowID
    ) {
        guard let members = state.workspaces[space]?.windows,
            members.contains(window), members.contains(holder)
        else { return }
        state.workspaces.withSpace(space) {
            $0.seat(window, inSlotOf: holder)
        }
        onLog(
            "swap here: w\(window.raw) seated in "
                + "w\(holder.raw)'s slot"
        )
    }
}
