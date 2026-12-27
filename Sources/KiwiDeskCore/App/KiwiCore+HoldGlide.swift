import AppKit
import Foundation

/// The two live seams a held resize glide needs (#1082), wired at
/// bootstrap like every other seam. Both are INERT by default on
/// `HoldGlide` — the inverted-seam shape tests-machine.md rules — because
/// the live frame clock is a `CADisplayLink` on a real screen and
/// a live default would build one in every suite that arms a
/// hold. `HoldGlideSeamTests` guards the inversion from both
/// sides: deleting a wiring reds as loudly as duplicating it.
extension KiwiCore {
    func wireHoldGlide() {
        wireGlideStep()
        wireGlideFrames()
        wireGlideEnd()
        wireFireBegan()
        // A fire and its glide are one undo step (#3515).
        wireLayoutUndoScope()
    }

    /// The glide re-issues the PRESS's own command with a scaled
    /// delta — never the Lua binding, whose body may do more than
    /// resize (the single-command tally refuses to arm on such a
    /// body, so re-running it would contradict the arming rule).
    /// Routing through `execute` keeps the capped writers, the
    /// refusal cues and the command contract exactly as a
    /// keypress has them: a glide step is a press like any other
    /// and does not get its own path.
    private func wireGlideStep() {
        keys.holdGlide.applyGlideStep = {
            [weak self] command, args, scale in
            guard let self,
                let axis = args.first?.stringValue,
                let delta = args.dropFirst().first?.numberValue
            else { return false }
            // The VERB the press ran, carried through the tally
            // rather than spelled here: `glidableCommands` owns
            // what may glide, and a hardcoded `"resize"` would
            // re-issue it for a press that ran something else the
            // moment that set widens (architect review,
            // 2026-08-29).
            //
            // The per-write scope the geometry paths read is set
            // by the state machine around this call
            // (`HoldGlide.isApplyingGlideStep`), not here, so a
            // re-wiring cannot forget it.
            self.beginLayoutGlide()  // #3515
            let response = self.execute(
                command,
                args: [.string(axis), .number(delta * scale)]
            )
            return response.isSuccess
        }
    }

    /// One `DisplayLink` on the screen the resized space lays out
    /// on, so a mixed-rate desk glides at the rate of the display
    /// being watched (the per-monitor rule in
    /// input-and-animation.md). The driver measures each frame's
    /// own `dt` and clamps a stalled one, which is what makes the
    /// ramp refresh-rate independent — and it reports a starved
    /// clock through its own live `onLog` default (#1084), which
    /// is the honest device check that the ramp is being ticked
    /// at all.
    private func wireGlideFrames() {
        keys.holdGlide.startFrames = { [weak self] tick in
            guard let self else { return {} }
            let screen =
                self.activeSpace.flatMap {
                    TilingEngine.screen(
                        for: $0.id,
                        in: self.state
                    )
                } ?? ScreenList.main
            guard let screen else { return {} }
            let driver = DisplayLinkDriver(screen: screen) { dt in
                tick(dt)
            }
            driver.start()
            return { [driver] in
                // Pause synchronously so no further frame lands,
                // but INVALIDATE off this turn: a glide can stop
                // from inside a frame callback (a refusal cue
                // reached mid-step), and tearing the link down
                // there can release the driver while its own
                // `fire` is still on the stack.
                //
                // Which reference is last matters, so state it
                // rather than the shorthand an earlier version
                // used (code review, 2026-08-29): the link
                // retains the driver AND this closure captures
                // it, so `invalidate()` alone is not fatal — it
                // is `cancelRun`'s `stopFrames = nil` right after
                // this call that drops the last one, still inside
                // the callback. Deferring keeps the driver alive
                // past the frame either way, and the link is
                // already paused so no frame lands between.
                driver.stop()
                DispatchQueue.main.async { driver.invalidate() }
            }
        }
    }

    /// The work a glide frame stands down, paid ONCE when the
    /// hold ends. Today that is the #674 track z-order arm:
    /// `scheduleZOrderRestore` runs immediately at
    /// `activeCount == 0`, so the settle that used to coalesce a
    /// whole hold into one restore is gone the moment glide
    /// frames write instantly — see the stand-down at `resize`'s
    /// own arm for the full argument. Firing here rather than per
    /// frame is also the correct ordering: the pile is scrambled
    /// at most once per hold.
    private func wireGlideEnd() {
        keys.holdGlide.onGlideEnd = { [weak self] in
            self?.scheduleTrackZOrderRestoreIfOverflowing()
            self?.endLayoutGlide()  // #3515
        }
    }

    /// Retire the #1090 floating base at the START of every
    /// press, which is the one moment that bounds it.
    ///
    /// It cannot hang off `onGlideEnd` beside the arm above, and
    /// both review lanes caught that independently: that seam
    /// fires only for a run that GLIDED, so an ordinary tap's
    /// record stands forever; and on the refusal path it fires
    /// synchronously from INSIDE the command that then records
    /// (`refuseShrinkAtMinimum` → `noteRefusal` → `cancelRun`),
    /// so a held shrink parked on a size floor clears before the
    /// write it was meant to undo. Either way a stale record
    /// survives, and a later hold that reaches this float — an
    /// arming press on a tiled window plus a focus change
    /// mid-hold — would base a glide frame on a frame from an
    /// unrelated press and jump the window.
    ///
    /// Clearing per PRESS closes both: every glide's record chain
    /// provably begins with its own arming press, because a glide
    /// can only arm from `endFire`, and `beginFire` ran first.
    /// Dropping this wiring has no visible symptom until that
    /// exact sequence, which is why `HoldGlideSeamTests` pins it
    /// by count from both sides.
    private func wireFireBegan() {
        keys.holdGlide.onFireBegan = { [weak self] in
            self?.tiler.animation.clearGlideCommanded()
        }
    }
}
