import Foundation

/// KiwiHub's Swap here with a window on a hidden Desktop (#2884):
/// the away window hops here into your slot, and yours leaves for
/// that Desktop into the away window's Space and slot. The hop goes
/// first, so a refusal at either step never strands yours on
/// another Desktop: a refused hop moves nothing, and a refused
/// Desktop move leaves a plain Move here. Each half is paid where
/// the window becomes addressable — yours at its departure
/// (`PendingSpaceAssignment`, #1150), the away window at its
/// arrival (Move here's owed filing, #2883) — and the two windows
/// trade their departure records whole, break provenance included.
/// Where the Space remembered for the away window is yours, Spaces
/// being shared across Desktops, the trade is a Desktop exchange
/// with traded slots inside one Space.
extension KiwiCore {
    /// Why Swap here would not trade away `away` with `partner`,
    /// read now; nil where it trades. Your full-screen window
    /// answers first (#2930), then what no swap can reach — a
    /// full-screen Space, a Desktop with no bridge — then each
    /// side's slot. The KiwiHub row and the press both read it.
    func awaySwapBlock(
        _ away: AwayWindow,
        partner: WindowID?,
        desktops: DesktopSnapshot
    ) -> JumpSwapBlock? {
        if let yours = yoursSwapBlock(partner) { return yours }
        if awayIsFullScreen(away, in: desktops) { return .fullScreen }
        let number = desktops.number(of: away.nativeSpace)
        guard canDriveDesktops, number != nil else {
            return .otherDesktop(number)
        }
        guard let partner, state.workspaces.space(of: partner) != nil,
            !state.isPocketed(partner)
        else { return .nothingHere }
        // A float holds no slot to hand over (#2509).
        if isEffectiveFloatForPlacement(partner) { return .yoursFloating }
        // An unfiled window's arrival takes its app rule (#1510).
        guard let theirs = state.rememberedSpaces[away.id]?.space else {
            return .unfiled
        }
        if awayIsSticky(away) { return .sticky }
        if awayFloats(away) { return .floating }
        // Yours lands in their Space through the Desktop move.
        if let number,
            let target = Self.desktopTarget(number: number, in: desktops),
            spaceLandingRefusal(theirs.raw, for: target) != nil
        {
            return .otherDesktop(number)
        }
        // Yours joins their Space: a membership write (#1150).
        if stickyMoveBlock(partner, to: theirs) != nil {
            return .yoursSticky
        }
        return nil
    }

    /// Swaps `away` with yours, from KiwiHub opened over `area`;
    /// a refusal is cued and moves nothing.
    func swapAwayHere(_ away: AwayWindow, on area: PlacementID?) {
        refreshAwayHosts()
        let away = state.awayWindows[away.id] ?? away
        let partner = jumpSwapPartner(in: moveHereSpace(in: area))
        let block = awaySwapBlock(
            away,
            partner: partner,
            desktops: desktopMemory.readDesktops()
        )
        if block == .yoursSticky, let partner,
            let theirs = state.rememberedSpaces[away.id]?.space,
            let scope = stickyMoveBlock(partner, to: theirs)
        {
            flashStickyMoveBlocked(partner, scope: scope)
            return
        }
        if block != nil {
            refuseJumpSwap(.window(away.id), on: area)
            return
        }
        guard let partner, let home = state.workspaces.space(of: partner)
        else { return }
        guard tradeAway(away, with: partner, into: home) else { return }
        // It may land on another screen than `home`'s (#2770).
        enterMoveHereSpace(home)
    }

    /// Whether `away` floats on its arrival: a hand float kept for
    /// it, or a float rule matching its app and the title it left
    /// with. A float holds no slot to take (#2509). A detection
    /// guess needs the window's AX facts and is not asked.
    private func awayFloats(_ away: AwayWindow) -> Bool {
        if state.keepsFloating(away.id, pid: away.pid) { return true }
        let app = AppRef(bundleID: away.appBundleID, name: away.appName)
        return eventLoop.floatRules.matches(
            app: app.listKey,
            title: away.title
        )
    }

    /// The two moves: the hop first, then yours through the Desktop
    /// move verb. A refused hop puts the away window's record back
    /// and moves nothing; a refused Desktop move leaves the hop a
    /// plain Move here, the record retired as a hop retires it.
    private func tradeAway(
        _ away: AwayWindow,
        with mine: WindowID,
        into home: SpaceID
    ) -> Bool {
        guard let bundleID = away.appBundleID?.lowercased(),
            let reach = awayReach(bundleID: bundleID),
            let entry = reach.windows.first(where: {
                $0.window.id == away.id
            }),
            hopDisplayKey(for: home, in: reach.snapshot) != nil,
            let theirs = state.rememberedSpaces[away.id]?.space
        else {
            cueWindowAction(.cannotSwapHiddenDesktop, on: mine)
            return false
        }
        // Taken ahead of the hop, whose re-file would promote its
        // holder; yours takes it whole at its departure.
        let traded = state.takeDepartureRecord(of: away.id)
        guard
            let hopped = hopAwayWindows(
                bundleID: bundleID,
                into: home,
                only: away.id
            ),
            hopped.contains(away.id)
        else {
            state.restoreDepartureRecord(traded, of: away.id)
            onLog("swap here: w\(away.id.raw) did not hop")
            cueWindowAction(.cannotSwapHiddenDesktop, on: mine)
            return false
        }
        let left = execute(
            "move_to_desktop",
            args: [
                .number(Double(entry.desktop)),
                .string(theirs.raw),
                .number(Double(mine.raw)),
            ]
        )
        // A hidden target departs nothing inside the verb, so the
        // trade lands on the record before the claim reads it.
        guard left.isSuccess,
            pendingSpace.carry(
                .init(slot: traded, partner: away.id),
                to: mine
            )
        else {
            state.restoreDepartureRecord(traded, of: away.id)
            state.retireDepartureRecord(of: away.id)
            jump.owe(
                away.id,
                in: home,
                at: wallClock(),
                relocates: true,
                hopped: true
            )
            onLog(
                "swap here: w\(away.id.raw) hops into space "
                    + "\(home.raw), w\(mine.raw) did not leave — "
                    + (left.error ?? "no departure owed")
            )
            cueWindowAction(.cannotSwapHiddenDesktop, on: mine)
            return true
        }
        jump.owe(
            away.id,
            in: home,
            at: wallClock(),
            relocates: true,
            hopped: true,
            slot: .init(holder: mine)
        )
        onLog(
            "swap here: w\(away.id.raw) hops into space \(home.raw), "
                + "w\(mine.raw) leaves for Desktop \(entry.desktop) "
                + "into space \(theirs.raw)"
        )
        return true
    }
}
