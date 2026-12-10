import Foundation

/// The float-tier raise owed while the tiled plane still moves
/// (#2284): a pan, an owed #804 pass, or a z-order restore armed or
/// draining lands tiles over floats raised ahead of it, so the
/// raise waits and is paid when the plane comes to rest.
@MainActor
final class FloatRaiseDebt {
    /// The focus the owed raise was owed to; one slot, so only the
    /// last focus raises. Dropped once another tile holds the focus,
    /// which schedules its own, and paid for a float that does.
    var owed: WindowID?
    /// Tiled z-order restores draining — never the float raise's
    /// own, which a newer focus must still supersede at once.
    var restoresInFlight = 0
}

extension KiwiCore {
    /// Whether a float raise issued now would land under tiles
    /// still moving: the one predicate the wait asks.
    var tiledPlaneMoving: Bool {
        tiler.animation.activeCount > 0
            || tiler.motionGate.owed != nil
            || pendingZOrderRestore
            || floatRaiseDebt.restoresInFlight > 0
    }

    /// What the tiled plane coming to rest pays (#2284, #2343): the
    /// deferred focus raise and the z-order restore that waited for
    /// it where the caller says they run, then the owed float raise,
    /// last so the floats land above both. The focus goes first: the
    /// restore's raises cannot beat the old key window (#2985).
    /// Every rest site takes this door, never a payer beside it.
    func tiledPlaneCameToRest(restore: Bool, focusRaise: Bool) {
        if focusRaise { runPendingFocusRaise() }
        if restore { runPendingZOrderRestore() }
        runPendingFloatRaise()
    }

    /// Pays the owed raise; the raise re-asks the predicate, so a
    /// restore this settle just started owes it again, to its own
    /// completion. A debt for a focus that has moved on to a tile is
    /// dropped: paying it would replace that focus's scheduled raise.
    func runPendingFloatRaise() {
        guard let id = floatRaiseDebt.owed else { return }
        floatRaiseDebt.owed = nil
        if raiseFloatsForFocusedFloat() { return }
        guard id == focusedWindowID else { return }
        raiseFloatsAbove(afterFocusing: id)
    }

    /// The raise a focused float's own focus never schedules, since
    /// it needs none for itself: tiles lifted ahead of it still stand
    /// over the other floats (#2985). True when the focus is a float,
    /// which takes the raise now or owes it to the plane's rest. Not
    /// while the key is already elsewhere, its follow still due: the
    /// hand-back would take it from there (#3826). A
    /// Space with no tile has no plane to lift the floats over, as in
    /// floating mode (#1286), save where another shown Space's floats
    /// ride the same raise (#3826).
    @discardableResult
    func raiseFloatsForFocusedFloat() -> Bool {
        guard let focus = focusedWindowID,
            focus == state.workspaces.lastFocused,
            isEffectiveFloatOnActiveSpace(focus)
        else { return false }
        guard let space = activeSpace,
            !floatRaiseFloor(of: space, excluding: focus).isEmpty
                || shownSpacesHoldFloat()
        else { return true }
        if tiledPlaneMoving {
            floatRaiseDebt.owed = focus
        } else {
            raiseLandingFloats(thenFocus: focus)
        }
        return true
    }
}
