import Accessibility
import AppKit
import Foundation

extension KiwiCore {
    /// Quiet-raises the windows that belong ABOVE the tiled
    /// plane: the active space's floating windows, and each other
    /// shown Space's over its own tiles (`floatRaisePasses`,
    /// #3826) — their stash
    /// restore repositions but cannot re-order, so a focus raise
    /// buries them behind full-frame tiled windows — and every
    /// FLOATING sticky window (visible on all spaces, never
    /// stashed, equally buried). The target set gates on
    /// `isFloating`, never `isSticky` alone (#418 tier model): a
    /// tiled-sticky window is a real layout participant on the
    /// active space (#414 v2) and stays on the tiled plane —
    /// raising it would pop a tile over its neighbors.
    ///
    /// Then hands focus over as the sequence's ordered final step
    /// (the `raiseSequentially` pattern: AXRaise on a foreign
    /// window activates its app and steals focus window by window,
    /// so the intended focus must be re-asserted after the raises).
    /// The raised floats are recorded in `zOrderRaiseEchoes` so
    /// their focus echoes are reverted rather than moving the ring
    /// onto them (see `KiwiCore+Events`); the re-assert never
    /// warps — it passes `warp: false`, marking a focus change
    /// that is maintenance, not intent (#689 made that flag the
    /// mechanism: a warp reaching `warpMouseToFocused` mid-drain
    /// is now HELD and re-fired, no longer swallowed) — so
    /// callers that want the pointer to follow warp at INTENT
    /// time, before calling this (as `focusSpace` does). With
    /// nothing to raise, focus is handed over directly. With no
    /// `focused`, `emptyHandOff` runs in its place, after the raises
    /// so none of them keeps the focus (#3826).
    func raiseFloatsAndSticky(
        thenFocus focused: WindowID?,
        emptyHandOff: EmptySwitchHandOff? = nil
    ) {
        // A raise starting now supersedes one scheduled or owed.
        deferred.cancel(.floatRaise)
        floatRaiseDebt.owed = nil
        // Read ahead of the hand-back, which moves the key window.
        let key = state.workspaces.lastFocused
        let owesAnother =
            focused.map { keyLeavingOwesFloatRaise(key, to: $0) } ?? false
        let passes = floatRaisePasses(excluding: focused)
        guard !passes.isEmpty else {
            if let focused {
                handBackFocus(to: focused, owesAnother: owesAnother)
            }
            if let emptyHandOff {
                // An older raise would lift what this switch stashed.
                _ = zOrderRaiseGeneration.bump()
                payEmptySwitch(emptyHandOff, raised: [])
            }
            return
        }
        // Stamp the floats so the focus echoes their AX raises emit
        // (AX couples raise with app activation) are reverted to the
        // real focus instead of moving the ring onto a float (#418);
        // the returned generation guards the handoff against a stale
        // sequence stealing focus back.
        let generation = stampZOrderRaise(
            passes.flatMap(\.ids),
            excluding: focused
        )
        logFloatRaise(passes, generation: generation)
        // What the floats must clear, and why the focused window
        // is not part of it, is argued on `raiseFloor`; which
        // members ARE a plane, on `floatRaiseFloor`.
        performZOrderSequence(passes, generation: generation) {
            [weak self] raised in
            guard let self else { return }
            self.landFloatRaise(
                thenFocus: focused,
                generation: generation,
                owesAnother: owesAnother
            )
            // Not generation-bound: a newer switch read the front app
            // this raise changed, so only this one can give it back.
            if let emptyHandOff {
                self.payEmptySwitch(emptyHandOff, raised: raised)
            }
        }
    }

    /// Names what a float raise is about to lift, and over what; the
    /// sequence logs what it sent.
    private func logFloatRaise(_ passes: [RaisePass], generation: Int) {
        func list(_ ids: [WindowID]) -> String {
            "[" + ids.map { "w\($0.raw)" }.joined(separator: " ") + "]"
        }
        let each = passes.map { "\(list($0.ids)) over \(list($0.floor))" }
        onLog("float raise \(generation): " + each.joined(separator: "; "))
    }

    /// The raise sequence's landing: hands focus back and re-stacks
    /// the anchor's overlays as its reorder event would — a float
    /// landing directly under the frontmost window separates the
    /// window from its ring, and that float's event re-stacks only
    /// its own (#2284). A stale sequence does neither. Where it
    /// `owesAnother`, the raise follows the hand-back: the window
    /// that held the key stood over its Space's floats until then
    /// (#3826).
    func landFloatRaise(
        thenFocus focused: WindowID?,
        generation: Int,
        owesAnother: Bool = false
    ) {
        guard generation == zOrderRaiseGeneration.value else {
            return
        }
        // The anchor, not `activeSpace?.focused`: a sticky
        // traveler homed elsewhere is never that slot (#1727).
        guard let focused, focused == focusedWindowID else { return }
        handBackFocus(to: focused, owesAnother: owesAnother)
        windowServer.restack(focused)
    }

    /// A refused focus (#1345) leaves the key where it was, so a raise
    /// owed behind it would owe itself again for good.
    private func handBackFocus(to focused: WindowID, owesAnother: Bool) {
        let landed = focusWindow(
            focused,
            refocusRetile: false,
            warp: false
        )
        if landed, owesAnother { scheduleFloatRaise(for: focused) }
    }

    /// The #412 raise a Space LANDING owes once its own retile
    /// placed the Space: the un-stashed floats come back above
    /// the tiled plane and focus returns to `id`. A no-op with no
    /// pass to raise — the caller has already focused `id`, so the
    /// direct hand-off would focus it twice.
    func raiseLandingFloats(thenFocus id: WindowID) {
        guard !floatRaisePasses(excluding: id).isEmpty else { return }
        raiseFloatsAndSticky(thenFocus: id)
    }

    /// Re-raises the float layer after focus lands on a tiled
    /// window, keeping floats above the just-focused window (#418).
    /// AX couples raise and focus, so the raised floats' apps
    /// activate; `raiseFloatsAndSticky` hands focus back and the
    /// float echoes are reverted (`zOrderRaiseEchoes`), so the
    /// ring stays on the focused tiled window while the floats keep
    /// their z-order above it. Called for a genuine (non-echo)
    /// focus report and for a commanded focus change (#2284), never
    /// for the hand-back, which would re-trigger it. An EFFECTIVE
    /// float needs no raise over itself (#1286), so its focus owes
    /// one only for the area `key` leaves.
    ///
    /// Coalesced through the `.floatRaise` deferred slot: a burst of
    /// focus changes (rapid clicks, held focus-nav) would otherwise
    /// pile one full raise sequence per focus, and their intermediate
    /// raises thrash the z-order — more than one tile transiently
    /// ends up over the float. The slot self-cancels on reschedule,
    /// so only the window focus finally settles on raises the floats,
    /// leaving exactly the focused tile above them. The body re-reads
    /// the focus anchor (`focusedWindowID`) so a stale target
    /// no-ops and a tiled-sticky traveler still counts (#1727).
    /// `key` is the window the focus came from: a float that took it
    /// off a shown Space's tile owes that Space's floats a raise
    /// (#3826).
    func raiseFloatsAbove(
        afterFocusing id: WindowID,
        leaving key: WindowID? = nil
    ) {
        // A float that owes none leaves a `.floatRaise` still pending
        // from a tile focus standing, which pays for it instead.
        let owes =
            isEffectiveFloatOnActiveSpace(id)
            ? keyLeavingOwesFloatRaise(key, to: id)
            : floatLayerTargets().contains(where: floatIsDrawn)
                || shownSpacesHoldFloat()
        guard owes else { return }
        scheduleFloatRaise(for: id)
    }

    /// The coalesced raise behind `raiseFloatsAbove` and a hand-back
    /// that owes one, which a focused float may hold (#3826).
    private func scheduleFloatRaise(for id: WindowID) {
        // This focus supersedes a raise owed to an earlier one.
        floatRaiseDebt.owed = nil
        deferred.schedule(.floatRaise, after: .milliseconds(50)) {
            [weak self] in
            guard let self else { return }
            guard id == self.focusedWindowID else {
                self.raiseFloatsForFocusedFloat()
                return
            }
            if self.tiledPlaneMoving {
                self.floatRaiseDebt.owed = id
                return
            }
            self.raiseLandingFloats(thenFocus: id)
        }
    }

    /// Stamps `ids` (except `focused`, whose echo is the intended
    /// focus) into the shared z-order echo ledger and bumps the
    /// generation, returning it for the completion's staleness guard.
    /// One home for the prune window and the skip-focused rule,
    /// shared by the float raise and the pile restores (#418/#425) so
    /// the two paths cannot drift.
    func stampZOrderRaise(
        _ ids: [WindowID],
        excluding focused: WindowID?
    ) -> Int {
        let now = wallClock()
        zOrderRaiseEchoes = zOrderRaiseEchoes.filter {
            now.timeIntervalSince($0.value)
                < Self.zOrderRaiseEchoWindow
        }
        for id in ids where id != focused {
            zOrderRaiseEchoes[id] = now
        }
        return zOrderRaiseGeneration.bump()
    }

    /// Drops the raise stamps of the targets the drain did NOT
    /// raise, once it has finished.
    ///
    /// Once it has FINISHED, not once it has decided: the plan is
    /// settled by the drain's first read, but the result only
    /// comes back when the sequence ends, so an unraised window
    /// can still swallow a click for up to `ZOrderDrain
    /// .restoreBudget`. Handing the plan back the moment it is
    /// computed would close that; it costs a second callback
    /// across the queue and the residue is bounded, so it is
    /// stated rather than denied (code review, 2026-08-02).
    ///
    /// A stamp is a promise that raise echoes are coming — held
    /// until it AGES out, never consumed (#689). Since the
    /// sequence raises only what is out of place (#684), most of
    /// a pile is stamped and never raised, and before this
    /// release a genuine CLICK on one of those windows was read
    /// as the echo for the stamp's whole second: the click did
    /// nothing and the user clicked twice (owner QA,
    /// 2026-08-02). Keyboard focus was unaffected, which is the
    /// tell — it never emits the report this ledger inspects.
    /// (#687's click-provenance escape has since narrowed what a
    /// lingering stamp can eat, but an unraised window's stamp
    /// is still a lie and still goes.)
    ///
    /// Stamping is still the wide set rather than the plan,
    /// because the plan is decided on the raise queue after this
    /// runs, and a raise whose window was NOT stamped is the worse
    /// failure — its echo moves the ring onto a pile-mate.
    ///
    /// Guarded on the sequence's generation, like the focus
    /// handoff beside it: a drain that finishes after a NEWER
    /// sequence stamped the same windows would otherwise clear
    /// that sequence's fresh stamps, leaving its raises' echoes
    /// unabsorbed — which is the focus slide this branch already
    /// shipped once. The newer sequence owns the ledger; a stale
    /// drain releases nothing (architect review, 2026-08-02).
    func releaseZOrderStamps(
        of targets: [WindowID],
        keeping raised: [WindowID],
        generation: Int
    ) {
        guard generation == zOrderRaiseGeneration.value else {
            return
        }
        let awaited = Set(raised)
        for id in targets where !awaited.contains(id) {
            zOrderRaiseEchoes[id] = nil
        }
    }
}
