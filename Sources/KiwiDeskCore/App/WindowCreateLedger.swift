import Foundation

/// Which windows WindowServer reported CREATED while KiwiDesk
/// watched, and when (#2478): the one fact that tells a window an
/// app just opened from one KiwiDesk is only now adopting — a boot
/// sweep, an unlock's heal, a re-track after a dropped removal.
/// `.windowCreated` carries no such provenance; the create
/// notification (#1877) does.
///
/// Fed only by `KiwiCore.windowServerChanged`. Closed by default:
/// until the WindowServer route reports itself active, `isLive`
/// is false and nothing reads as created, so a host without the
/// private route — and every test core — keeps the pre-#2478
/// behaviour.
@MainActor
final class WindowCreateLedger {
    /// How long after its create a window still counts as new:
    /// the launch follow's own bound, which covers a create
    /// adopted by the heal rather than its AX notification
    /// (`LaunchFollowIntent.drainWindow`).
    static let bound: TimeInterval = LaunchFollowIntent.drainWindow

    /// Whether the WindowServer route delivers creates. A stop
    /// forgets every create, since destroys are no longer heard.
    var isLive = false {
        didSet { if !isLive { created = [:] } }
    }

    private var created: [WindowID: Date] = [:]

    /// Records a create, kept until the window's destroy or the
    /// route's stop: a hidden window shown again gets no second
    /// create (#2867).
    func noteCreated(_ id: WindowID, at now: Date) {
        created[id] = now
    }

    /// Forgets a destroyed window, so a reused id is not new.
    func noteDestroyed(_ id: WindowID) {
        created[id] = nil
    }

    /// When `id` was created, while within the bound of `now`;
    /// nil when the route is not live, the window predates it, or
    /// the create is older than the bound.
    func createdAt(_ id: WindowID, now: Date) -> Date? {
        guard isLive, let at = created[id],
            now.timeIntervalSince(at) < Self.bound
        else { return nil }
        return at
    }

    /// Whether `id`'s create landed while live and is at least
    /// the bound older than `now`: a known window, not new.
    func createdBeforeBound(_ id: WindowID, now: Date) -> Bool {
        guard isLive, let at = created[id] else { return false }
        return now.timeIntervalSince(at) >= Self.bound
    }
}
