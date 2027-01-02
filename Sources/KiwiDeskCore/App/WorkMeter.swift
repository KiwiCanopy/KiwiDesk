import Foundation
import os

/// Counts the work the engine does (#1508): retiles, the frames
/// and parks a pass issues or skips, and every raw AX call with
/// its duration, split by thread. Read and reset through the
/// `cliOnly` `get_work_counters` verb; intervals ride the `work`
/// signpost category for Instruments.
///
/// Thread-safe: AX calls are counted from the per-app frame
/// queues as well as the main actor. A process global because
/// the raw AX call sites are static, so AX calls always count
/// into `.shared`; everything else counts into the meter
/// `TilingEngine.meter` holds, which a test may replace.
public final class WorkMeter: Sendable {
    /// The production meter every unwired site records into.
    public static let shared = WorkMeter()

    /// The `work` signpost category (`KiwiLog.subsystem`).
    static let signposter = OSSignposter(
        subsystem: KiwiLog.subsystem,
        category: "work"
    )

    /// Monotonic counts since the last reset. Durations are
    /// nanoseconds.
    public struct Counts: Sendable, Equatable {
        public var events = 0
        public var retiles = 0
        public var retileNanos = 0
        public var retileMaxNanos = 0
        public var reissuePasses = 0
        public var spaceSwitches = 0
        public var barRenders = 0
        public var barNanos = 0
        public var barMaxNanos = 0
        public var borderSyncs = 0
        public var borderNanos = 0
        public var borderMaxNanos = 0
        public var barShowsSkipped = 0
        /// Space Bar shows that moved no frame and redrew content
        /// alone (#2086).
        public var barContentRedraws = 0
        public var shelfShowsSkipped = 0
        public var spaceBarViewsMinted = 0
        public var shelfStandsSkipped = 0
        public var framesIssued = 0
        public var framesSkipped = 0
        public var parksIssued = 0
        public var parksSkipped = 0
        /// Passes the motion gate held, and passes it ran with a
        /// held debt merged in (#804).
        public var passesHeld = 0
        public var passesMerged = 0
        /// The Space switch settle's share of the six above, plus
        /// how many settles asked (#1964) — measurement for #1910,
        /// retired with #1964's ruling.
        public var settlePasses = 0
        public var settleFramesIssued = 0
        public var settleFramesSkipped = 0
        public var settleParksIssued = 0
        public var settleParksSkipped = 0
        public var settlePassesHeld = 0
        public var settlePassesMerged = 0
        public var framesCoalesced = 0
        public var queuedJobs = 0
        public var queueWaitNanos = 0
        public var queueWaitMaxNanos = 0
        public var axMainCalls = 0
        public var axMainNanos = 0
        public var axMainMaxNanos = 0
        public var axOffMainCalls = 0
        public var axOffMainNanos = 0
        /// The frame queues' own AX writes and reads, counted at
        /// `FrameWriter.live` (#1508, #4060): a share of the
        /// off-main AX calls above, with their time. Enhanced UI
        /// toggles are counted, not timed: one per hold, not per
        /// frame.
        public var frameWrites = 0
        public var frameWriteNanos = 0
        public var frameWriteMaxNanos = 0
        public var frameReads = 0
        public var frameReadNanos = 0
        public var frameEnhancedUIWrites = 0
        /// Passes over every observed app (`reconcileAll`, #2347),
        /// counted at the static site, so on `.shared` alone.
        public var bulkReconciles = 0
    }

    /// One field of `Counts`, which the lock's closure carries.
    typealias Counter = WritableKeyPath<Counts, Int> & Sendable

    private struct State {
        var counts = Counts()
        var settling = false
        var since: UInt64
    }

    private let state: OSAllocatedUnfairLock<State>

    /// Monotonic nanoseconds; replaceable so a test pins time.
    let now: @Sendable () -> UInt64

    public init(
        now: @escaping @Sendable () -> UInt64 = {
            DispatchTime.now().uptimeNanoseconds
        }
    ) {
        self.now = now
        state = OSAllocatedUnfairLock(initialState: State(since: now()))
    }

    /// Adds `amount` to one counter.
    func add(_ key: Counter, _ amount: Int = 1) {
        state.withLock {
            $0.counts[keyPath: key] += amount
            if $0.settling, let share = Self.settleShare(of: key) {
                $0.counts[keyPath: share] += amount
            }
        }
    }

    private static func settleShare(
        of key: Counter
    ) -> Counter? {
        switch key {
        case \.framesIssued: \Counts.settleFramesIssued
        case \.framesSkipped: \Counts.settleFramesSkipped
        case \.parksIssued: \Counts.settleParksIssued
        case \.parksSkipped: \Counts.settleParksSkipped
        case \.passesHeld: \Counts.settlePassesHeld
        case \.passesMerged: \Counts.settlePassesMerged
        default: nil
        }
    }

    /// Counts what `body` issues as the settle's share too;
    /// nests.
    func settle<T>(_ body: () -> T) -> T {
        let outer = state.withLock {
            let outer = $0.settling
            $0.settling = true
            $0.counts.settlePasses += 1
            return outer
        }
        defer { state.withLock { $0.settling = outer } }
        return body()
    }

    /// Adds a duration to a total, raising its maximum.
    func addDuration(
        _ nanos: Int,
        total: Counter,
        max: Counter
    ) {
        state.withLock {
            $0.counts[keyPath: total] += nanos
            if nanos > $0.counts[keyPath: max] {
                $0.counts[keyPath: max] = nanos
            }
        }
    }

    /// Runs one raw AX call, counting it against the calling
    /// thread. Every `AXUIElement…` call in Core goes through
    /// here (`WorkMeterAXSeamTests`).
    @discardableResult
    func ax<T>(
        isMain: Bool = Thread.isMainThread,
        _ call: () -> T
    ) -> T {
        let start = now()
        let result = call()
        let nanos = Int(clamping: now() &- start)
        state.withLock {
            if isMain {
                $0.counts.axMainCalls += 1
                $0.counts.axMainNanos += nanos
                if nanos > $0.counts.axMainMaxNanos {
                    $0.counts.axMainMaxNanos = nanos
                }
            } else {
                $0.counts.axOffMainCalls += 1
                $0.counts.axOffMainNanos += nanos
            }
        }
        return result
    }

    /// Runs one frame-queue AX write or read, counting it under
    /// `key` (`frameWrites` or `frameReads`) with its duration.
    func frameAX<T>(
        _ key: Counter,
        _ call: () -> T
    ) -> T {
        let start = now()
        let result = call()
        let nanos = Int(clamping: now() &- start)
        state.withLock {
            $0.counts[keyPath: key] += 1
            if key == \.frameWrites {
                $0.counts.frameWriteNanos += nanos
                if nanos > $0.counts.frameWriteMaxNanos {
                    $0.counts.frameWriteMaxNanos = nanos
                }
            } else {
                $0.counts.frameReadNanos += nanos
            }
        }
        return result
    }

    /// Opens one retile's signpost interval and returns its
    /// close, which records the pass's duration.
    func beginRetile(_ pass: RetilePass) -> () -> Void {
        let id = Self.signposter.makeSignpostID()
        let state = Self.signposter.beginInterval(
            "retile",
            id: id,
            "\(String(describing: pass), privacy: .public)"
        )
        let start = now()
        if pass.reissues, !pass.probes { add(\.reissuePasses) }
        return { [self] in
            Self.signposter.endInterval("retile", state)
            add(\.retiles)
            addDuration(
                Int(clamping: now() &- start),
                total: \.retileNanos,
                max: \.retileMaxNanos
            )
        }
    }

    /// A counted, timed main-actor job.
    enum Span {
        case bars, borders

        var fields:
            (
                count: Counter,
                total: Counter,
                max: Counter
            )
        {
            switch self {
            case .bars: (\.barRenders, \.barNanos, \.barMaxNanos)
            case .borders:
                (\.borderSyncs, \.borderNanos, \.borderMaxNanos)
            }
        }
    }

    /// Starts timing one pass of `span`; the returned call counts
    /// it and records its duration.
    func begin(_ span: Span) -> () -> Void {
        let start = now()
        return { [self] in
            let f = span.fields
            add(f.count)
            addDuration(
                Int(clamping: now() &- start),
                total: f.total,
                max: f.max
            )
        }
    }

    /// Counts one Space switch (`switchSpace`, the command and
    /// gesture door; not boot, wake or a Desktop switch) and marks
    /// it on the signpost timeline.
    func noteSpaceSwitch() {
        add(\.spaceSwitches)
        Self.signposter.emitEvent("space switch")
    }

    /// Stamps a frame job's enqueue; the returned call, run
    /// first on the per-app queue, records how long it waited.
    func queued() -> @Sendable () -> Void {
        let start = now()
        return { [self] in
            add(\.queuedJobs)
            addDuration(
                Int(clamping: now() &- start),
                total: \.queueWaitNanos,
                max: \.queueWaitMaxNanos
            )
        }
    }

    /// The counts and the seconds they cover; `reset` starts a
    /// new window.
    func snapshot(reset: Bool) -> (counts: Counts, seconds: Double) {
        state.withLock {
            let taken = $0.counts
            let at = now()
            let seconds = Double(at &- $0.since) / 1e9
            if reset {
                $0.counts = Counts()
                $0.since = at
            }
            return (taken, seconds)
        }
    }
}
