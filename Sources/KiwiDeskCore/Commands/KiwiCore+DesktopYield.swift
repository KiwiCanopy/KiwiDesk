import AppKit
import Foundation

/// The focus KiwiDesk hands to the desktop, and the report that
/// hand-over draws (#446, #3861).
@MainActor
final class DesktopYield {
    /// One hand-over: the app that got the key, and when.
    struct Echo {
        let pid: pid_t
        let at: Date
    }

    /// Focuses the desktop and answers the app that owns it, or nil
    /// where it stood down. nil in unit tests; `start()` wires it.
    var focus: (@MainActor () -> pid_t?)?
    /// The last hand-over. Ends by age, never by its report, as every
    /// echo ledger does (#689).
    fileprivate(set) var echo: Echo?
}

extension KiwiCore {
    /// How long after a hand-over the desktop app's focus report is
    /// still its echo. Sized as `zOrderRaiseEchoWindow`.
    static let desktopYieldEchoWindow: TimeInterval = 1.0

    /// Finder's bundle id, lower-cased as `ManagedWindow` stores it.
    static let finderBundleID = "com.apple.finder"

    /// Hands the key to the desktop. The one door: a caller that took
    /// the seam itself would leave Finder's report to be followed.
    func yieldToDesktop() {
        guard let pid = desktopYield.focus?() else { return }
        desktopYield.echo = .init(pid: pid, at: wallClock())
    }

    /// Drops the desktop app's report for a window off the active
    /// Space, right after KiwiDesk handed it the key (#3861): no
    /// follow, no last focus. A click on the window, or a later focus
    /// KiwiDesk itself gave it, is honored.
    func consumeDesktopYieldEcho(
        _ id: WindowID,
        effects: AppliedEffects,
        now: Date
    ) -> Bool {
        guard let echo = desktopYield.echo,
            now.timeIntervalSince(echo.at) < Self.desktopYieldEchoWindow,
            let window = state.windows[id], window.pid == echo.pid,
            state.renderSpace(of: window) != state.workspaces.activeSpace,
            !recentClickReached(id, now: now),
            (selfRaiseStamp(id, now: now) ?? .distantPast) <= echo.at
        else { return false }
        onLog("focus: w\(id.raw) is the desktop yield's echo, dropped")
        if let before = effects.trackersBefore {
            state.workspaces.restore(before)
        }
        updateBorders()
        updateMarks()
        return true
    }

    /// Hands key focus to the desktop when a move empties the
    /// focused display's space (#446). macOS exposes no "focus the
    /// empty desktop" API, so we activate Finder (the desktop's
    /// owner) — but only when doing so cannot teleport the user to
    /// another Space (option 3, per ui-designer):
    ///   • Finder has no document windows anywhere → clean activate,
    ///     the desktop simply becomes frontmost.
    ///   • Finder has a window on a currently-visible space (any
    ///     display) → activate surfaces it on-screen, no switch.
    ///   • Finder's windows live only on non-visible spaces →
    ///     SKIP. Activating would jump Spaces (the "switch to a
    ///     Space with open windows" setting); leaving focus to
    ///     swallow keystrokes matches stock macOS's "last window
    ///     closed, no key window" state and is recoverable with a
    ///     click.
    /// Finder whose only windows are *minimized* also skips (it is
    /// off-screen, indistinguishable from other-space via the
    /// WindowServer) — an over-conservative but safe missed
    /// activation, not a teleport.
    func focusDesktop() -> pid_t? {
        guard
            let finder = NSRunningApplication.runningApplications(
                withBundleIdentifier: Self.finderBundleID
            ).first,
            AXHelper.activationStaysHere(pid: finder.processIdentifier)
        else { return nil }
        finder.activate()
        return finder.processIdentifier
    }
}
