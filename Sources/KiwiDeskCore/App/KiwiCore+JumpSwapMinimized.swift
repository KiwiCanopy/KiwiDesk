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
    /// each side's slot. The KiwiHub row and the press both read it.
    func minimizedSwapBlock(
        _ record: StateCoordinator.MinimizedWindow,
        partner: WindowID?
    ) -> JumpSwapBlock? {
        if let yours = yoursSwapBlock(partner) { return yours }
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

    /// Restores `record` toward yours, from KiwiHub opened over
    /// `area`; a refusal is cued and restores nothing.
    func swapMinimizedHere(
        _ record: StateCoordinator.MinimizedWindow,
        on area: PlacementID?
    ) {
        let partner = jumpSwapPartner(in: moveHereSpace(in: area))
        guard minimizedSwapBlock(record, partner: partner) == nil,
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
            slot: .minimizes(holder: partner)
        )
        openOrFocus.deminiaturize(record.pid, record.id)
        activateApp(record.pid)
        onLog(
            "swap here: w\(record.id.raw) restores into space "
                + "\(home.raw), w\(partner.raw) minimizes at its arrival"
        )
    }

    /// The trade's second half, after `window`'s arrival was filed
    /// and its focus paid: `holder` is minimized, then `window` is
    /// seated in its slot. Nothing is written unless both still
    /// tile side by side in `space`, and nothing is seated unless
    /// the minimize took.
    func tradeMinimized(
        _ window: WindowID,
        for holder: WindowID,
        in space: SpaceID
    ) {
        guard let members = state.workspaces[space]?.windows,
            members.contains(window), members.contains(holder),
            let held = state.windows[holder],
            !isEffectiveFloatForPlacement(window),
            !isEffectiveFloatForPlacement(holder)
        else {
            onLog(
                "swap here: w\(window.raw) filed as a plain Move here — "
                    + "w\(holder.raw) no longer beside it"
            )
            return
        }
        guard
            openOrFocus.miniaturize(
                held.pid,
                holder,
                eventLoop.element(for: holder)
            )
        else {
            onLog(
                "swap here: w\(window.raw) filed as a plain Move here — "
                    + "w\(holder.raw) did not minimize"
            )
            return
        }
        seat(window, in: space, holder: holder)
        onLog("swap here: w\(holder.raw) minimized")
    }
}
