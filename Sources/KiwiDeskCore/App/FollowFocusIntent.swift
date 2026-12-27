import Foundation

/// A focus one operation owes a window, paid at that window's
/// ARRIVAL — an intent, not a focus call, since the window is
/// not tracked yet: it sits on an unshown Desktop where AX does
/// not list it. Two instances drain on the one `.windowCreated`
/// arm: `KiwiCore.followFocus` (`move_to_desktop_and_follow`,
/// #1007) and `DesktopMemory.returnFocus` (a Desktop return,
/// #1207) — same drain key, the arriving window; same
/// cardinality, one pending. The follow outranks the return. A
/// closed own window re-shown needs no instance since #1414: a
/// return from a close takes the focus in the fold. Bounded: an
/// unpaid debt must not fire minutes later. A third such ledger
/// weighs a third instance before minting (#890); the launch
/// follow was weighed and keyed by app instead
/// (`LaunchFollowIntent`, #1599), paid only where the fold's app
/// rule placed the window, which neither instance's window is.
@MainActor
final class FollowFocusIntent {
    /// Maximum duration focus debt remains claimable (5.0s, #1007).
    static let drainWindow: TimeInterval = 5.0

    private var pending: (window: WindowID, at: Date)?

    /// The one clock the debt is stamped and aged on — the core's
    /// `wallClock`, wired in `KiwiCore+Bootstrap`, which
    /// `makeTestCore` freezes (#2341, tests-timing.md ▸ age-bounded
    /// ledgers). No method takes a time of its own, so a stamp
    /// and its read cannot come from two clocks (#1852).
    var clock: () -> Date = Date.init

    /// Records that `id` is owed a focus at its arrival.
    func record(_ id: WindowID) {
        pending = (id, clock())
    }

    /// Claims the owed focus if `isPayable` says it can be paid
    /// now (#1007). Three outcomes: paid clears, EXPIRED clears
    /// unpaid, and a live-but-unpayable debt is left standing for
    /// a later drain. The drain runs at the ARRIVAL, deliberately:
    /// a settle is not scoped to the owing window, so an unrelated
    /// switch inside the window would have paid the debt and
    /// yanked focus mid-swipe (review, #1007).
    func claim(
        if isPayable: (WindowID) -> Bool
    ) -> WindowID? {
        guard let window = owed(), isPayable(window)
        else { return nil }
        pending = nil
        return window
    }

    /// The live debt, unpaid: nil once expired (which drops it)
    /// or absent. A READ for the arrival fold's mirror and the
    /// settle's stand-down (#1207); `claim` is the one payer.
    func owed() -> WindowID? {
        guard let pending else { return nil }
        guard
            clock().timeIntervalSince(pending.at) < Self.drainWindow
        else {
            self.pending = nil
            return nil
        }
        return pending.window
    }

    /// Retires the debt unpaid (#1207): a Desktop return owes the
    /// window of THAT return, so the arrival arm forgets the last
    /// return's before deciding whether to owe a new one.
    func forget() {
        pending = nil
    }

    /// Retires the debt only where it names `id` — a window that
    /// closed while away (#1146) can never arrive to be paid, and
    /// a debt left standing would hold the settle's refocus down
    /// for nothing. Any other debt is untouched.
    func retire(_ id: WindowID) {
        guard pending?.window == id else { return }
        pending = nil
    }

    /// Follows a native-tab re-key (#308). Diagnosis is narrated
    /// at the two ends (recorder logs the debt, payer logs the
    /// payment) — a trace carrying the first without the second is
    /// a window that never came back.
    func rekey(old: WindowID, new: WindowID) {
        guard let pending, pending.window == old else { return }
        self.pending = (new, pending.at)
    }
}
