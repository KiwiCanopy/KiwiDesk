import AppKit
import CoreGraphics
import Foundation

// The #677 answer channels that cannot ride an event, and the
// one narration point every channel shares.
//
// A REFUSED size produces no notification — macOS only reports
// a size that changed — and a monocle probe does not even move
// the window, so an ask can be answered by silence. Waiting
// for echoes therefore starved the ladder (device QA,
// 2026-08-18: "several focus changes until it realigns"). The
// settle probe closes that: a grace after a probing window's
// animation settles, its frame is read back directly — the
// `StrandDetector` shape, promoted from QA logger to
// production answer channel — and the observation runs at
// delivery. A first refusal additionally re-asks once on its
// own, so a single visit to a layout completes the whole
// ladder: dance, probe, confirm, place.

/// One #677 answer channel, typed so the settled/raw verdict
/// and the log name cannot drift apart (#1049 review): each
/// call site used to pair a free-form string with a bare
/// `settledRead:` literal, and a wrong literal on a new channel
/// would reintroduce #1049 for that channel with no red. A
/// SETTLED channel reads past the app's chance to revert — the
/// probe waits out `sizeBoundProbeGraceSeconds` — so only it
/// may clear learning on a compliance; a raw echo can be the
/// transient half of a comply-then-snap-back.
enum SizeAnswerChannel: String {
    case moveEcho = "move echo"
    case resizeEcho = "resize echo"
    case settleProbe = "settle probe"

    /// The one application point of the settled/raw verdict.
    var isSettledRead: Bool { self == .settleProbe }
}

extension KiwiCore {
    /// Grace before the read-back, after the SETTLE — the
    /// `StrandDetector`'s number and argument — so a late final
    /// echo is not misread; it is inside the applier's 1 s echo
    /// grace, which runs from the last set, so the retile a probe
    /// read triggers is never echo-quiet (#1439's trust exists
    /// for that). Also load-
    /// bearing for the probe's SETTLED classification (#1049):
    /// it must outlast an app-side transient-compliance hold,
    /// the longest observed being the Android emulator's ~0.4 s
    /// comply-then-snap-back (capture 2026-08-27) — a retune
    /// below that hold re-opens #1049 through the settled door.
    static let sizeBoundProbeGraceSeconds = 0.6

    /// Wired to `AnimationEngine.onWindowSettled` in Bootstrap,
    /// and to `TilingEngine.onInstantLayoutAsk` for a layout ask
    /// written instantly (Reduce Motion, animations off), which
    /// never settles: an app easing its own resize echoes a size
    /// it passes through, and only a read past it tells that from
    /// a refusal (#2187). `observeSizeAnswer` calls it for a raw
    /// echo off an edge-band ask, on any pass (#4224).
    /// Gated on the learner still wanting an answer for this
    /// window's last ask AND the state frame not already
    /// showing compliance — so the overwhelmingly common settle
    /// (a complying window whose echo landed) schedules
    /// nothing.
    /// Single-flight per window (#4139): every call, a declined
    /// one included, supersedes a pending read, since each read
    /// answers the newest ask — two reads of one stale frame
    /// would count as two observations.
    func scheduleSizeBoundProbe(_ id: WindowID) {
        let generation = sizeBoundProbes.supersede(id)
        guard
            let current = state.windows[id]?.frame.size,
            tiler.wantsAnswerProbe(id, currentSize: current)
        else { return }
        sizeBoundProbes.schedule(Self.sizeBoundProbeGraceSeconds) {
            [weak self] in
            self?.fireSizeBoundProbe(id, generation, rearms: 0)
        }
    }

    /// How often a probe re-arms behind unsettled writes before it
    /// gives up, each re-arm at most one grace (#4139).
    static let sizeBoundProbeMaxRearms = 50

    /// Re-arms a probe whose read would overtake our own writes
    /// (#4139): it reads only once every frame block for the window
    /// has returned and the grace has passed since the last one.
    private func fireSizeBoundProbe(
        _ id: WindowID,
        _ generation: UInt64,
        rearms: Int
    ) {
        guard sizeBoundProbes.isCurrent(id, generation) else { return }
        let grace = Self.sizeBoundProbeGraceSeconds
        let busy = tiler.framesInFlight(id)
        let age = tiler.secondsSinceSet(id) ?? grace
        if !busy, age >= grace {
            runSizeBoundProbe(id)
            return
        }
        guard rearms < Self.sizeBoundProbeMaxRearms else {
            // A hung app teaches nothing: no bound is assumed.
            onLog(
                "size bound probe for window \(id.raw) gave up: "
                    + "its writes never settled for the grace"
            )
            return
        }
        sizeBoundProbes.schedule(busy ? grace : grace - age) {
            [weak self] in
            self?.fireSizeBoundProbe(id, generation, rearms: rearms + 1)
        }
    }

    /// The probe body — named so a test drives it without
    /// waiting out the grace (the `runBorderResync` precedent).
    /// The read rides the #618 coalescer's per-app queues under
    /// its own kind, so it never coalesces against live echoes,
    /// and one stalled app delays only its own probe.
    func runSizeBoundProbe(_ id: WindowID) {
        guard let element = eventLoop.element(for: id),
            let pid = state.windows[id]?.pid
        else { return }
        eventLoop.axReads.request(
            .settleProbe,
            window: id,
            element: element,
            pid: pid
        ) { [weak self] frame in
            self?.observeSizeAnswer(
                id,
                size: frame.size,
                channel: .settleProbe
            )
        }
    }

    /// Narrates the pass's corroboration probes (#1439): the
    /// loop cannot log, so `KiwiCore.retile` drains them after
    /// the pass, beside the confirmation that armed them.
    func narrateCorroborationProbes() {
        for (id, size) in tiler.takeIssuedCorroborationProbes() {
            onLog(
                "size bound corroboration probe for window "
                    + "\(id.raw): asking "
                    + "\(Int(size.width))x\(Int(size.height))"
            )
        }
    }

    /// One observation, whatever the channel — the settle
    /// probe, a moved echo, a resized echo. A confirmation
    /// places the residue immediately and says so in the log: a
    /// learned bound changes real geometry, and a silent change
    /// is the #611 class of failure. A first refusal (a fresh
    /// candidate) re-asks once, so the ladder completes without
    /// waiting for the user to cause another retile; an updated
    /// candidate does NOT re-ask, which is what keeps a slow
    /// complying app's catch-up from looping probes. A raw echo
    /// off an edge-band ask only schedules the settled read (#4224).
    /// The channel carries the settled/raw verdict (#1049) —
    /// `SizeAnswerChannel.isSettledRead` is its one owner, and
    /// `SizeBoundLearner.observe` the argument.
    func observeSizeAnswer(
        _ id: WindowID,
        size: CGSize,
        channel: SizeAnswerChannel
    ) {
        let hadCandidate =
            tiler.candidateSizeBound(for: id) != nil
        let answer = tiler.observeEchoAnswer(
            id,
            size: size,
            settledRead: channel.isSettledRead
        )
        if answer.owesSettledRead {
            scheduleSizeBoundProbe(id)
            return
        }
        if answer.confirmed {
            onLog(
                "size bound confirmed for window \(id.raw) at "
                    + "\(Int(size.width))x\(Int(size.height)) "
                    + "(\(channel.rawValue)); placing residue"
            )
            retile()
            return
        }
        if answer.performedProbe {
            onLog(
                "corroboration probe complied for window "
                    + "\(id.raw); re-asking the layout"
            )
            retile()
            return
        }
        if !hadCandidate,
            tiler.candidateSizeBound(for: id) != nil
        {
            onLog(
                "size bound candidate for window \(id.raw) "
                    + "(\(channel.rawValue)); probing once more"
            )
            retile()
            return
        }
        if answer.answeredHeldProbe {
            onLog(
                "corroboration probe answered for window "
                    + "\(id.raw); placing the held frame"
            )
            retile()
        }
    }
}
