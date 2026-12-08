import CoreGraphics

/// Windows `track` met on the normal layer at no drawable size,
/// waiting until they draw (#3828).
struct DrawWait {
    /// One window's wait. Its deadline is set once and no pass
    /// restarts it; an entry past it is the window's spent mark
    /// until adoption, the app's detach or the loop's stop.
    struct Entry {
        let pid: pid_t
        let app: AppRef
        let deadline: ContinuousClock.Instant
        /// Whether the poll still reads it; off once handed over.
        var polling = true
    }

    var pending: [WindowID: Entry] = [:]
    /// The longest a window waits before it is adopted undrawn,
    /// as BetterDisplay's 1x1 helper is (#2840). Set from the
    /// core's timings at bootstrap.
    var cap = CoreTimings().transientRetrackDelay
    /// SkyLight's bounds for a window the public list may not hold
    /// yet; never an AX read.
    var readBounds: (WindowID) -> CGRect? = {
        SkyLight.windowBounds(CGWindowID($0.raw))
    }
    /// Fired when no entry is polled; the core arms its poll.
    var onArm: @MainActor () -> Void = {}

    var isPolling: Bool { pending.values.contains { $0.polling } }
}
