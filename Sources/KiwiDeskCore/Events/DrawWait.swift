import CoreGraphics

/// Windows `track` met on the normal layer at no drawable size,
/// waiting until they draw (#3828). AX announces a window before
/// the WindowServer has sized it: Telegram's menu reads level 0,
/// 0x0, then rises to the screen-saver level; about a third of
/// ordinary windows announce the same way and draw in tens of ms.
struct DrawWait {
    struct Entry {
        let pid: pid_t
        let app: AppRef
        let deadline: ContinuousClock.Instant
    }

    /// One poll's SkyLight answer for a waiting window. Telegram's
    /// menu moved level and size in one 8 ms sample, three of three
    /// (device, 2026-12-08), so one settled read hands it over.
    struct Reading {
        let level: Int?
        let bounds: CGRect?

        /// Gone, risen off the normal layer, or drawn: `track`
        /// may judge it now.
        var settled: Bool {
            bounds == nil || level != 0
                || FloatDetection.drawsVisibly(bounds: bounds)
        }
    }

    var pending: [WindowID: Entry] = [:]
    /// The longest a window waits before it is adopted undrawn,
    /// as BetterDisplay's 1x1 helper is (#2840).
    var cap = CoreTimings().transientRetrackDelay
    /// SkyLight's bounds for a window the public list may not hold
    /// yet; read per poll, never on AX.
    var readBounds: (WindowID) -> CGRect? = {
        SkyLight.windowBounds(CGWindowID($0.raw))
    }
    /// Fired when the table leaves empty; the core arms its poll.
    var onArm: @MainActor () -> Void = {}
}
