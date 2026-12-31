import ApplicationServices
import Foundation

/// KiwiHub's Swap here with a minimized window (#2884 ▸ Ruling):
/// the two trade states. The minimized window is restored and
/// filed beside yours through Move here's own un-minimize; at its
/// arrival yours is minimized, and only once that write took is
/// the arrival seated in your slot. Every other outcome leaves a
/// plain Move here and yours untouched, never a half-swap:
/// design-decisions ▸ Swap here, *Amended* (#2884).
extension KiwiCore {
    /// Why Swap here would not trade `record` with `partner`, read
    /// now; nil where it trades. Yours answers first (#2930), then
    /// its Desktop, then each side's slot. The KiwiHub row and the
    /// press both read it.
    func minimizedSwapBlock(
        _ record: StateCoordinator.MinimizedWindow,
        partner: WindowID?,
        away: JumpMoveBlock?
    ) -> JumpSwapBlock? {
        if let yours = yoursSwapBlock(partner) { return yours }
        // Its un-minimize would stay on its own Desktop (#4233).
        if case .otherDesktop(let number) = away {
            return .otherDesktop(number)
        }
        if record.isExtra { return .floating }  // #4525
        if let block = partnerSlotBlock(partner) { return block }
        let app = AppRef(bundleID: record.bundleID, name: record.app)
        if arrivalFloats(
            record.id,
            pid: record.pid,
            app: app,
            title: record.title
        ) {
            return .floating
        }
        return nil
    }

    /// Why yours holds no slot to hand a minimized window (#2884),
    /// nil where it does: in a Space, as a pocketed window never is,
    /// and tiled, since a float holds no slot (#2509).
    func partnerSlotBlock(_ partner: WindowID?) -> JumpSwapBlock? {
        guard let partner, state.workspaces.space(of: partner) != nil
        else { return .nothingHere }
        if isEffectiveFloatForPlacement(partner) { return .yoursFloating }
        return nil
    }

    /// Whether a window coming back floats on its arrival: a hand
    /// float kept for it, or a float rule matching its app and the
    /// title it left with. A float holds no slot to take (#2509).
    /// A detection guess needs the window's AX facts and is asked
    /// only at the arrival.
    func arrivalFloats(
        _ id: WindowID,
        pid: pid_t,
        app: AppRef,
        title: String
    ) -> Bool {
        if state.keepsFloating(id, pid: pid) { return true }
        return eventLoop.floatRules.matches(app: app.listKey, title: title)
    }

    /// Restores `record` toward yours, from KiwiHub opened over
    /// `area`; a refusal is cued and restores nothing.
    func swapMinimizedHere(
        _ record: StateCoordinator.MinimizedWindow,
        on area: PlacementID?
    ) {
        let partner = jumpSwapPartner(in: moveHereSpace(in: area))
        guard
            minimizedSwapBlock(
                record,
                partner: partner,
                away: awayMoveBlock(record.id)
            ) == nil,
            let partner, let home = state.workspaces.space(of: partner)
        else {
            refuseJumpSwap(.window(record.id), on: area)
            return
        }
        enterMoveHereSpace(home)
        jump.owe(
            record.id,
            in: home,
            at: wallClock(),
            relocates: true,
            minimizes: partner
        )
        openOrFocus.deminiaturize(record.pid, record.id)
        activateApp(record.pid)
        onLog(
            "swap here: w\(record.id.raw) restores into space "
                + "\(home.raw), w\(partner.raw) minimizes at its arrival"
        )
    }

    /// The trade's second half, a main-queue turn after `window`'s
    /// arrival was filed and its focus paid: `holder` is minimized,
    /// then `window` is seated in its slot and the Space laid out.
    /// Nothing is written unless both still tile side by side in
    /// `space`, and nothing is seated unless the minimize took.
    /// `holder` is the one the arrival named: a re-key in between
    /// trades nothing, a plain Move here.
    func tradeMinimized(
        _ window: WindowID,
        for holder: WindowID,
        in space: SpaceID
    ) {
        if let refusal = minimizedTradeRefusal(window, holder, space) {
            onLog(
                "swap here: w\(window.raw) filed as a plain Move here — "
                    + refusal
            )
            return
        }
        guard
            openOrFocus.miniaturize(holder, eventLoop.element(for: holder))
        else {
            onLog(
                "swap here: w\(window.raw) filed as a plain Move here — "
                    + "w\(holder.raw) did not minimize"
            )
            return
        }
        recordingLayoutStep("swap_here") {
            seat(window, in: space, holder: holder)
            retile()
        }
        onLog("swap here: w\(holder.raw) minimized")
    }

    /// Why the trade's second half writes nothing, nil where it
    /// goes ahead; each reason logged apart for a device trace.
    private func minimizedTradeRefusal(
        _ window: WindowID,
        _ holder: WindowID,
        _ space: SpaceID
    ) -> String? {
        let members = state.workspaces[space]?.windows ?? []
        if !members.contains(window) {
            return "it landed outside space \(space.raw)"
        }
        if !members.contains(holder) || state.windows[holder] == nil {
            return "w\(holder.raw) is no longer in space \(space.raw)"
        }
        if isEffectiveFloatForPlacement(window) {
            return "it floats on its arrival"
        }
        if isEffectiveFloatForPlacement(holder) {
            return "w\(holder.raw) floats"
        }
        return nil
    }
}
