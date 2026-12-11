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
    /// The last hand-over. Never ends by its report, as no echo
    /// ledger does (#689): by age, or by one of the two enders below.
    fileprivate(set) var echo: Echo?
    /// Counts the hand-overs, so a give-back sees a newer one.
    fileprivate(set) var handed = 0
    /// The window the desktop took the key from, owed to its app once
    /// the user leaves it (`KiwiCore+DesktopKeyReturn`).
    var taken: DesktopKeyTaken?
    /// nil in unit tests; `start()` wires it.
    var giveBack: DesktopKeyReturn?
    /// The give-back under way. Never cleared, so it says nothing
    /// about whether one is.
    var returning: Task<Void, Never>?
    let handOver = DesktopKeyHandOver()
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
        stampDesktopYield(pid)
    }

    private func stampDesktopYield(_ pid: pid_t) {
        noteOwnActivation(pid)
        desktopYield.echo = .init(pid: pid, at: wallClock())
        desktopYield.handed += 1
    }

    /// The desktop holds the key, so a report from here on is a pick
    /// of the user's (#3861). One still being read is not: it was
    /// asked ahead of this, as ahead of any commanded focus (#1088).
    func desktopTookKey() {
        desktopYield.echo = nil
        eventLoop.lastCommandedFocus = .now
    }

    /// Another app came forward by the user's own act, so the desktop
    /// app's next report is their return to it. macOS reports an app
    /// once as it comes forward: dropped, that pick would be lost for
    /// good (#3861). A late landing of our own raise ends nothing.
    func endDesktopYield(leftFor pid: pid_t, now: Date) {
        guard let echo = desktopYield.echo, echo.pid != pid,
            !broughtForward(appOf: pid, before: echo.at, now: now)
        else { return }
        desktopYield.echo = nil
    }

    /// Whether KiwiDesk raised a window of `pid` just ahead of the
    /// hand-over, for the focus or for the stacking order: both can
    /// bring its app forward late. A raise behind it is the user's.
    private func broughtForward(
        appOf pid: pid_t,
        before handed: Date,
        now: Date
    ) -> Bool {
        let raised = selfRaiseStamps.filter {
            freshSelfRaise($0.key, now: now)
        }
        let stacked = zOrderRaiseEchoes.filter {
            now.timeIntervalSince($0.value) < Self.zOrderRaiseEchoWindow
        }
        return (Array(raised) + Array(stacked)).contains {
            $0.value <= handed && state.windows[$0.key]?.pid == pid
        }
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
        undoReport(of: id, effects)
        updateBorders()
        updateMarks()
        return true
    }

    /// Focuses the active Space's screen's desktop, and answers the
    /// app that owns it (#446, #3848). The key lands a moment later;
    /// nil where nothing was handed over.
    func focusDesktop() -> pid_t? {
        guard
            let finder = NSRunningApplication.runningApplications(
                withBundleIdentifier: Self.finderBundleID
            ).first
        else { return nil }
        let pid = finder.processIdentifier
        guard let machine = desktopKeyMachine(finder) else {
            return activateGated(finder) ? pid : nil
        }
        let anchor = focusedWindowID
        desktopYield.handOver.run(
            app: pid,
            machine: machine,
            standing: { [weak self] in self?.focusedWindowID == anchor },
            onTaken: { [weak self] window in
                self?.desktopYield.taken = window.map {
                    .init(pid: pid, window: WindowID($0))
                }
            },
            onSent: { [weak self] in self?.stampDesktopYield(pid) },
            onLanded: { [weak self] in self?.desktopTookKey() },
            onLog: { [weak self] in self?.onLog($0) }
        )
        return pid
    }

    /// The public fallback: Finder comes forward unless that could
    /// switch Desktops for a window it keeps elsewhere (#446).
    private func activateGated(_ finder: NSRunningApplication) -> Bool {
        guard
            AXHelper.activationStaysHere(pid: finder.processIdentifier)
        else {
            onLog("focus: Finder could switch Desktops, left alone")
            return false
        }
        noteOwnActivation(finder.processIdentifier)
        finder.activate()
        return true
    }

    /// The live hand-over, nil where this macOS lacks a call it needs.
    private func desktopKeyMachine(
        _ finder: NSRunningApplication
    ) -> DesktopKeyHandOver.Machine? {
        func missing(_ piece: String) -> DesktopKeyHandOver.Machine? {
            onLog("focus: no \(piece) for the desktop, activating Finder")
            return nil
        }
        guard SkyLight.canHandKeyToDesktop else {
            return missing("SkyLight focus call")
        }
        guard
            let serial = SkyLight.processSerial(
                of: finder.processIdentifier
            )
        else { return missing("process serial") }
        guard
            let display = state.workspaces.activeSpace.flatMap({
                state.workspaces.display(of: $0)
            }),
            let uuid = desktopMemory.readDisplayUUID(display),
            let desktop = SkyLight.desktopWindow(displayUUID: uuid)
        else { return missing("window") }
        return .init(
            // Off the main actor: a slow Finder must not hold it.
            key: { pid in
                await Task.detached(priority: .userInitiated) {
                    AXHelper.desktopKey(pid: pid)
                }.value
            },
            release: { SkyLight.post(.release, for: $0, to: serial) },
            take: {
                SkyLight.post(.take, for: $0 ?? desktop, to: serial)
            },
            bringForward: {
                SkyLight.bringForward(serial, keying: desktop)
            },
            activate: { [weak self] in _ = self?.activateGated(finder) },
            front: { [weak self] in self?.frontmostPIDProvider?() },
            sleep: { try? await Task.sleep(for: $0) }
        )
    }
}
