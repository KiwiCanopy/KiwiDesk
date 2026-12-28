import Foundation

/// The ordinary pass an explicit apply owes (#2785, #3808). An
/// apply's pass probes past learned bounds and plates nothing, so
/// a window that refused its cell there is plated, and the track
/// weights healed, only by an ordinary pass after it. One `.event`
/// pass, once the apply's frames have landed and the settle probe
/// has read them, settles the desk on what they answered.
extension KiwiCore {
    /// How long the body waits between looks.
    static let applySettlePassDelay: Duration = .milliseconds(
        Int(sizeBoundProbeGraceSeconds * 1000) + 200
    )

    /// The longest the pass waits from the last apply before it
    /// runs anyway, so a window that never rests cannot hold it.
    static let applySettlePassBound: Duration = .seconds(5)

    /// Arms the pass. `retile` calls it for every apply pass that
    /// runs, and the body re-arms through it while the apply's
    /// frames still land, carrying the first arm's `deadline` and
    /// whether the last look found every window at rest. An apply
    /// burst owes one pass, the slot being cancel-and-replace.
    func oweApplySettlePass(
        until deadline: ContinuousClock.Instant? = nil,
        restedAtLastLook: Bool = false
    ) {
        let deadline = deadline ?? .now + Self.applySettlePassBound
        deferred.schedule(.applySettlePass, after: Self.applySettlePassDelay) {
            [weak self] in
            self?.payApplySettlePass(
                until: deadline,
                restedAtLastLook: restedAtLastLook
            )
        }
    }

    /// The body: the pass runs once two looks a delay apart find no
    /// tracked window moving, so the settle probe, which reads a
    /// grace after each window's own settle, has read first — asked
    /// per window, the pass reading every answer — or once the
    /// deadline has passed. A slow app's read can still land after
    /// the pass and waits for the next one. Accepted; a longer
    /// delay only slows every Save.
    func payApplySettlePass(
        until deadline: ContinuousClock.Instant,
        restedAtLastLook: Bool
    ) {
        let rests = !applyFramesLanding()
        if ContinuousClock.now < deadline, !(rests && restedAtLastLook) {
            oweApplySettlePass(until: deadline, restedAtLastLook: rests)
            return
        }
        payOwedSizeChecks()  // #4236
        retile()
    }

    /// Whether some tracked window is still moving.
    func applyFramesLanding() -> Bool {
        state.windows.all.contains {
            tiler.animation.isAnimating(window: $0.id)
        }
    }
}
