import Foundation

/// The app a left press brought forward (#3905): a click on its
/// Dock icon, or on one of its windows or panels. A placement
/// bounce (#1161) is an app taking the focus with no input, so a
/// focus report from the app the user's press activated is their
/// pick, never a bounce. The press is bound to the FIRST app that
/// comes forward within `LaunchFollowIntent.pressGrace` of it,
/// once, so an app grabbing the focus after it is still bounced.
@MainActor
struct PressedActivation {
    /// A press no activation has claimed yet.
    private var press: Date?
    /// The app the last bound press activated, and the press time.
    private var picked: (pid: pid_t, at: Date)?

    /// Notes a left press at `at`. A press one of KiwiDesk's bars
    /// absorbed is none: its own command takes the focus there,
    /// and an app it did not activate must not claim it.
    mutating func notePress(at: Date, absorbed: Bool) {
        press = absorbed ? nil : at
    }

    /// Binds the waiting press to `pid`, the app that came forward
    /// at `now`, where the press is no older than `pressGrace`.
    /// Either way the press is spent: the first activation after
    /// a press is the one it caused.
    mutating func noteActivation(of pid: pid_t, now: Date) {
        guard let at = press else { return }
        press = nil
        guard now.timeIntervalSince(at) <= LaunchFollowIntent.pressGrace
        else { return }
        picked = (pid, at)
    }

    /// The pid a press activated, while `now` is inside the
    /// placement echo window after that press: a report of its
    /// app there answers the press, not a placement. It is the
    /// pid the activation announced, which may be a sibling
    /// process of the window's own (#1785), so a reader compares
    /// it through `EventLoop.names(_:appOf:)`.
    func pick(now: Date) -> pid_t? {
        guard let picked,
            now.timeIntervalSince(picked.at) < PlacementLedger.echoWindow
        else { return nil }
        return picked.pid
    }
}
