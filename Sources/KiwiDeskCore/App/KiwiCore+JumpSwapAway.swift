import Foundation

/// KiwiHub's Swap here with a window on a hidden Desktop (#2884):
/// yours leaves for that Desktop into the away window's Space and
/// rank, and the away window hops here into your slot. Each half
/// is paid where the window becomes addressable — yours at its
/// departure (`PendingSpaceAssignment`, #1150), the away window at
/// its arrival (Move here's owed filing, #2883) — so nothing is
/// written ahead of a move that may not land. Where the Space
/// remembered for the away window is yours, Spaces being shared
/// across Desktops, the trade is a Desktop exchange with traded
/// ranks inside one Space.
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
        if state.keepsFloating(away.id, pid: away.pid) { return .floating }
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

    /// The two moves: yours first, through the Desktop move verb,
    /// so its gates refuse before anything moves; then the hop,
    /// every check of which ran ahead of yours.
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
        let rank = state.departedSlots[away.id]?.rank
        let index = state.workspaces[home]?.windows.firstIndex(of: mine)
        let left = execute(
            "move_to_desktop",
            args: [
                .number(Double(entry.desktop)),
                .string(theirs.raw),
                .number(Double(mine.raw)),
            ]
        )
        guard left.isSuccess else {
            onLog(
                "swap here: w\(mine.raw) did not leave — "
                    + (left.error ?? "refused")
            )
            return false
        }
        if let rank { pendingSpace.carry(rank: rank, to: mine) }
        // Every check of the hop ran above, in this turn; what can
        // still refuse it is a census read that changed or a bridge
        // that refused. Yours is then gone and the away window keeps
        // its Space and rank, cued rather than silent.
        guard
            let hopped = hopAwayWindows(
                bundleID: bundleID,
                into: home,
                only: away.id
            ),
            hopped.contains(away.id)
        else {
            onLog(
                "swap here: w\(mine.raw) left for Desktop "
                    + "\(entry.desktop), w\(away.id.raw) did not hop"
            )
            if let focused = focusedWindowID {
                cueWindowAction(.cannotSwapHiddenDesktop, on: focused)
            }
            return false
        }
        // Its rank is yours now; it arrives into your slot.
        state.retireDepartureRecord(of: away.id)
        jump.owe(
            away.id,
            in: home,
            at: wallClock(),
            relocates: true,
            hopped: true,
            slot: index.map { .init(holder: mine, index: $0) }
        )
        onLog(
            "swap here: w\(mine.raw) leaves for Desktop "
                + "\(entry.desktop) into space \(theirs.raw), "
                + "w\(away.id.raw) hops into space \(home.raw)"
        )
        return true
    }
}
