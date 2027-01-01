import AppKit
import os

/// One app's share of a chunked pass. Attach for the startup
/// scan, reconcile for the startup sweep — the two passes differ
/// only in the step they queue and in what their driver does when
/// the queue empties.
enum BootScanStep {
    case attach(RunningApp, scanWindows: Bool)
    case reconcile(RunningApp)

    var pid: pid_t {
        switch self {
        case .attach(let app, _): app.pid
        case .reconcile(let app): app.pid
        }
    }

    var name: String {
        switch self {
        case .attach(let app, _): app.ref.bundleID ?? app.ref.name
        case .reconcile(let app): app.ref.bundleID ?? app.ref.name
        }
    }
}

/// Which pass is open, so the epilogue below knows whether the
/// scan summary and `publishDisplays` are owed.
///
/// A pass owns its own identity end to end — the signpost name AND
/// the deferred slot its chunks are scheduled in. Handing the slot
/// in at the call site instead let two passes share one key, which
/// cancels a continuation and stalls a pass with no epilogue and
/// no readiness publication.
enum BootScanPass {
    case scan
    case sweep

    /// The `os_signpost` interval name — one derivation, since
    /// opening and closing an interval under different names
    /// leaves an unclosed span in Instruments.
    var signpostName: StaticString {
        switch self {
        case .scan: "startupScan"
        case .sweep: "startupSweep"
        }
    }

    /// The deferred slot this pass's chunks ride. Distinct per
    /// pass: sharing one would let the sweep cancel the scan's
    /// next chunk.
    var deferredKey: DeferredTasks.Key {
        switch self {
        case .scan: .bootScan
        case .sweep: .startupSweep
        }
    }
}

/// What the caller needs to decide whether to schedule another
/// chunk, and what the readiness signal reads (#802).
struct BootScanProgress {
    let scanned: Int
    let total: Int
    let finished: Bool
}

/// The chunked pass's own state. A holder rather than eight more
/// stored properties on `EventLoop`, which is already at the
/// §2.1 sweet spot.
struct BootScanState {
    /// Apps this pass has not visited yet.
    var pending: [BootScanStep] = []
    /// Apps visited, and apps the pass started with. `scanned`
    /// counts every app *looked at*, including the ones that
    /// attach to nothing — `BootPhase` carries why the honest
    /// count is that one and not the attach tally.
    var scanned = 0
    var total = 0
    var pass: BootScanPass = .scan
    /// Whether a pass is open. An explicit flag rather than the
    /// signpost interval's presence: `publishDisplays` and the
    /// summary line are production behavior, and gating them on a
    /// diagnostics handle means a change to signposting silently
    /// changes what boot does.
    var passOpen = false
    /// The per-app bound, raised ONLY while a queued step runs
    /// (#803). Not "while a pass is open": the run loop is live
    /// between chunks, so an AX-driven attach, an activation
    /// reconcile or a Desktop-switch `reconcileAll` lands *inside*
    /// a pass and must never be cut short — only the boot work
    /// this pass queued trades completeness for latency.
    var stepBudget: Duration?
    /// Apps a budget cut short, waiting for their completing
    /// reconcile — one queue for BOTH passes' epilogues, so the
    /// sweep's deferrals join the chain rather than replacing it.
    ///
    /// Here rather than on `BootRun` because this is where the
    /// reset already lives: `stop()` replaces this struct
    /// wholesale, and `stop()` is the only path to the
    /// `!isRunning` a later `beginScan` needs — so a boot cannot
    /// begin carrying the last one's queue. Held on the run
    /// instead, it was the one boot-scoped ledger nothing reset —
    /// and a `stop()` mid-drain then left it non-empty forever,
    /// so every later launch read "a chain is already running",
    /// scheduled none, and abandoned every deferred app for the
    /// session.
    var pendingDrain: [(pid_t, AppRef)] = []
    /// Apps a budget already cut short THIS boot. A pass skips
    /// them outright rather than paying the same blocking call
    /// again: the measured outlier cost 4004 ms at attach, then
    /// 5008 ms in the sweep, for one app that answers nothing
    /// (owner's device log, 2026-08-12).
    ///
    /// Cleared with the rest of this struct by `stop()` — the
    /// only way to reach a state where a new `beginScan` can run,
    /// so the list cannot cross a boot. Deliberately NOT cleared
    /// when the drain takes the deferrals: the boot tail drains a
    /// second before the sweep opens, so clearing there handed
    /// the sweep an empty list and it paid the outlier again.
    var unresponsiveApps: Set<pid_t> = []
    /// Apps a budget cut short, with the ref their completing
    /// reconcile needs. Taken by the epilogue of whichever pass
    /// deferred them — both passes budget, so both drain.
    var deferredApps: [pid_t: AppRef] = [:]
    /// The open pass's interval and its start.
    var interval: OSSignpostIntervalState?
    var began: ContinuousClock.Instant?
}
