import Foundation

/// Jump to window's two actions (#1875): Jump focuses a row's
/// window wherever it is, and Move here moves it into the Space
/// the user is on first. Whatever is picked takes the focus. Both
/// reuse the doors the bars and Open or Focus already take.
extension KiwiCore {
    /// Focuses `target`: a window on another Space switches the way
    /// a bar row's pick does, one on an away Desktop is reached
    /// over the bridge, a minimized one is restored and followed,
    /// and a hidden app is brought forward.
    public func jump(to target: JumpEntry.Target) {
        withUserMotion {
            switch target {
            case .hiddenApp(let pid):
                activateApp(pid)
            case .window(let id):
                jumpToWindow(id)
            }
        }
    }

    /// Moves `target` into the Space `area` shows — the area
    /// KiwiHub opened over, read at the pick (#3572) — else the
    /// active Space, and focuses it at its arrival (#2791). Returns
    /// false, cued, where it cannot move. A hidden app has no
    /// window to move yet: it is unhidden, and the window it brings
    /// back focused is moved here at its report.
    @discardableResult
    public func moveHere(
        _ target: JumpEntry.Target,
        on area: PlacementID? = nil
    ) -> Bool {
        withUserMotion {
            guard let active = moveHereSpace(in: area) else {
                jump(to: target)
                return true
            }
            // Out of the pocket and here is the pocket's own way.
            if case .window(let id) = target,
                state.isPocketed(id)
            {
                // Out on the panel's screen: its gates first.
                if canTakePocketOut(id) { enterMoveHereSpace(active) }
                return takePocketOut(id)
            }
            guard case .window(let id) = target else {
                if case .hiddenApp(let pid) = target {
                    moveHiddenApp(pid, into: active, matching: nil)
                } else {
                    jump(to: target)
                }
                return true
            }
            if let window = state.windows[id] {
                return moveTracked(window, into: active)
            }
            if let away = state.awayWindows[id] {
                return moveAway(away, into: active)
            }
            if let parked = minimizedRecord(id) {
                // Filed here at its arrival, wherever it lands.
                enterMoveHereSpace(active)
                jump.owe(id, in: active, at: wallClock(), relocates: true)
                openOrFocus.deminiaturize(parked.pid, id)
                activateApp(parked.pid)
            }
            return true
        }
    }

    private func jumpToWindow(_ id: WindowID) {
        // A pick takes the pocket out (#2446); one on another
        // Desktop comes out where the reach pays its focus (#4233).
        if state.isPocketed(id), state.awayWindows[id] == nil {
            // Refused in the beat before it is filed away, or with
            // its app hidden: the app's focus report takes it out.
            if !takePocketOut(id), let pid = state.pocketSlot(of: id)?.pid {
                activateApp(pid)
            }
            return
        }
        if let window = state.windows[id] {
            // A full-screen window keeps its own macOS Space, which
            // no KiwiDesk Space switch reaches (#670): it is raised
            // there (#2939).
            guard !window.isFullscreen else {
                jumpToFullScreen(id, pid: window.pid)
                return
            }
            // The bar lists' one pick (#1946): a Space Bar row on
            // another Space, an App Bar row where it is drawn — a
            // sticky window renders here, whatever its home.
            let space = state.workspaces.space(of: id)
            let elsewhere =
                space != state.workspaces.activeSpace && !window.isSticky
            pickBarRow(id, on: elsewhere ? space : nil)
            return
        }
        if let away = state.awayWindows[id] {
            // No bridge reaches a full-screen Space (#2930, #2939).
            if awayIsFullScreen(away, in: desktopMemory.readDesktops()) {
                jumpToFullScreen(id, pid: away.pid)
                return
            }
            guard reachJumpTarget(away) else {
                onLog(
                    "jump: w\(id.raw) not reached on its Desktop — "
                        + "app activated"
                )
                activateApp(away.pid)
                return
            }
            return
        }
        if let parked = minimizedRecord(id) {
            // An un-minimize is an open: the launch follow carries
            // the user to the Space it lands in (#1599).
            if let unminimized = AppRef(
                bundleID: parked.bundleID,
                name: parked.app
            ).listKey {
                oweLaunchFollow(unminimized)
            }
            // Where no rule carries it away it lands here, and is
            // focused; where the follow switches, this stands down.
            if let active = state.workspaces.activeSpace {
                jump.owe(id, in: active, at: wallClock(), relocates: false)
            }
            openOrFocus.deminiaturize(parked.pid, id)
            activateApp(parked.pid)
        }
    }

    /// False where the census or the switch refused.
    private func reachJumpTarget(_ away: AwayWindow) -> Bool {
        guard let bundleID = away.appBundleID?.lowercased(),
            let reach = awayReach(bundleID: bundleID),
            let entry = reach.windows.first(where: {
                $0.window.id == away.id
            })
        else { return false }
        return reachAwayWindow(
            entry.window,
            desktop: entry.desktop,
            snapshot: reach.snapshot,
            verb: "jump_to_window"
        )
    }

    private func moveTracked(
        _ window: ManagedWindow,
        into active: SpaceID
    ) -> Bool {
        let name = window.title.isEmpty ? window.appName : window.title
        // The one verdict KiwiHub's rows are drawn by (#2885).
        switch moveHereVerdict(window, into: active) {
        case .fullScreen:
            cueWindowAction(.cannotMoveHereFullScreen, on: window.id)
            return false
        case .sticky(let scope):
            // The sticky gate's own refusal, cued.
            flashStickyMoveBlocked(window.id, scope: scope)
            return false
        case .focusOnly:
            enterMoveHereSpace(active)
            pickBarRow(window.id, on: nil)
            return true
        case nil:
            break
        }
        enterMoveHereSpace(active)
        if state.workspaces.space(of: window.id) != active {
            let moved = execute(
                "move_to_space",
                args: [.string(active.raw), .number(Double(window.id.raw))]
            )
            // The membership is the verdict as well as the answer —
            // a construction net: the gate asked above reads the
            // same display for the placed active Space, so no
            // fixture reaches it (guard-prover, 2026-10-12).
            guard moved.isSuccess,
                state.workspaces.space(of: window.id) == active
            else {
                cueWindowAction(.cannotMoveHere(window: name), on: window.id)
                return false
            }
        }
        pickBarRow(window.id, on: nil)
        return true
    }

    /// Hops the window onto the Desktop its screen shows, filed
    /// into `active`, and owes it the focus at its arrival.
    private func moveAway(
        _ away: AwayWindow,
        into active: SpaceID
    ) -> Bool {
        // The row's own verdict: a full-screen window stays (#2930).
        let fullScreen = awayIsFullScreen(
            away,
            in: desktopMemory.readDesktops()
        )
        guard !fullScreen else {
            cueWindowAction(.cannotMoveHereFullScreen, on: away.id)
            return false
        }
        guard let bundleID = away.appBundleID?.lowercased(),
            let hopped = hopAwayWindows(
                bundleID: bundleID,
                into: active,
                only: away.id
            ),
            hopped.contains(away.id)
        else {
            cueWindowAction(
                .cannotMoveHere(
                    window: away.title.isEmpty ? away.appName : away.title
                ),
                on: away.id
            )
            return false
        }
        // It may land on another screen than `active`'s (#2770).
        enterMoveHereSpace(active)
        jump.owe(
            away.id,
            in: active,
            at: wallClock(),
            relocates: true,
            hopped: true
        )
        return true
    }

    /// The Space a Move here from `area` files into: the one that
    /// area shows, else the active one (#2791, #3572). KiwiHub's
    /// list, its Layout line and its Desktops side read it too, so
    /// every "here" names the Space the pick lands in.
    func moveHereSpace(in area: PlacementID?) -> SpaceID? {
        area.flatMap { state.workspaces.activeSpace(on: $0) }
            ?? state.workspaces.activeSpace
    }

    /// The Space an away window filed onto `display`'s shown Desktop
    /// takes: the active Space where it lays out there, else the
    /// screen's first area's (#2791). It reads the screen, never an
    /// area: a split screen's away filing is not KiwiHub's "here",
    /// which is `moveHereSpace(in:)`.
    func awayFilingSpace(on display: DisplayID?) -> SpaceID? {
        display.flatMap { state.workspaces.activeSpace(on: $0) }
            ?? state.workspaces.activeSpace
    }

    /// Makes `space` active, through the #2548 hand-off, once a move
    /// into it passed its gates: a refusal switches nothing, and the
    /// owed arrival focus pays in the active Space.
    func enterMoveHereSpace(_ space: SpaceID) {
        guard space != state.workspaces.activeSpace else { return }
        switchSpace(to: space, warp: true)
    }
}
