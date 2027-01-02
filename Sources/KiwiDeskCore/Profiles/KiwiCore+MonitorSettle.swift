import Foundation

/// Waiting out an in-between screen layout before choosing a
/// profile (#1612): macOS reports one on some transitions, and a
/// profile chosen for it is a full apply reverted a moment later.
/// A screen-count change resolves the Spaces onto the reported
/// screens at once and owes the profile choice until the reports
/// stop; the measurements are on the issue.
extension KiwiCore {
    /// The quiet a screen-count change waits for: about three
    /// times the longest in-between report measured.
    nonisolated static let monitorSettleDefault: Duration = .seconds(1)

    /// The longest a flapping topology can hold the choice off —
    /// a fixed bound, not a multiple of the delay, so a short test
    /// delay cannot turn it into a synchronous settle mid-burst.
    nonisolated static let monitorSettleBound: Duration = .seconds(5)

    /// Whether a profile choice is owed to a pending settle.
    var monitorSettlePending: Bool {
        deferred.isScheduled(.monitorSettle)
    }

    /// Whether this display report owes a settle: any report while
    /// one is pending, or a change of screen COUNT after the first
    /// report (`priorCount` 0 is boot). A same-count re-report
    /// decides at once.
    func monitorChangeSettles(priorCount: Int) -> Bool {
        monitorSettlePending
            || (priorCount > 0
                && priorCount != state.workspaces.allDisplays.count)
    }

    /// Resolves the Spaces onto the reported screens NOW — the
    /// bars' re-home and the #1175 heal never wait — and settles
    /// once no report has arrived for `timings.monitorSettleDelay`,
    /// bounded so a flapping topology still decides. A nil delay
    /// (tests) settles inline: both steps run, only the wait goes.
    func scheduleMonitorSettle() {
        resolveSpaceDisplays()
        guard let delay = timings.monitorSettleDelay else {
            settleMonitorChange()
            return
        }
        deferred.schedule(
            .monitorSettle,
            after: delay,
            maxWait: max(delay, Self.monitorSettleBound)
        ) { [weak self] in
            self?.settleMonitorChange()
        }
    }

    /// The owed profile choice, and the one retile a settled
    /// change takes — the event's own stands down for it.
    func settleMonitorChange() {
        deferred.cancel(.monitorSettle)
        retireOrphanedHealSeeds()
        // Read before the choice, whose own apply may focus.
        let owed = unplugFocusStanding()
        // Never inside `settlingReturns`, which a same-count change
        // runs in its report's own turn (#4451).
        settleScreenChanges()
        settlingReturns { handleScreenChange(announcing: true) }
        // A restore follow the choice paid (#3191) outranks it.
        let followed =
            !state.settling.restoreFollowed && payUnplugFocus(owed)
        state.settling = SettlingReading()
        emitMonitorChange()
        // The follow's switch laid the screens out (#11).
        guard !followed else { return }
        guard !defersEventRetiles else {
            deferredEventRetile = true
            return
        }
        retile()
    }

    /// Any profile apply outranks a pending settle — a user's
    /// `load_profile` inside the wait must not be undone when it
    /// fires — while the `monitor_change` it owed still fires, and
    /// the new screen's drawn wallpaper once the apply is in (#3925).
    func supersedeMonitorSettle() {
        guard monitorSettlePending else { return }
        deferred.cancel(.monitorSettle)
        state.settling = SettlingReading()
        desktopMemory.returnedScreens = nil
        emitMonitorChange()
        Task { @MainActor [weak self] in self?.drawForConnectedScreens() }
    }
}
