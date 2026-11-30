import Foundation

/// The one monitor-change write of a profile (#3648): a count's
/// default that loads for screens no profile holds takes them.
extension KiwiCore {
    /// Stores the connected setup, in its live base order, under
    /// `name`, the count's default that just loaded for it (#3648 ▸
    /// per-Mac default ruling): a default is deliberate, so its
    /// Screen pins stick as Use's do. A ruled exception to "a
    /// monitor change never claims", and no claim: nothing holds the
    /// setup, so nothing is stripped. Run for a screen report alone —
    /// never an in-between one or a re-choice after an edit — and
    /// never during a sync's adoption. The #36 fit is now
    /// exact, so the profile reads clean. A count the profile does
    /// not know stores nothing: it runs with the suggestion for the
    /// session, and only Use or a Save adds a count (#3644 ▸
    /// data-model ruling 1).
    func storeDefaultSetup(_ name: String) {
        let live = liveFingerprints
        guard sync.adopting == 0, !live.isEmpty,
            var profile = try? profiles.read(name: name),
            profile.knows(count: live.count),
            profile.set(matching: live) == nil,
            !isOwnedElsewhere(live, than: name)
        else { return }
        profile.upsert(liveMonitorSet, reordering: false)
        do {
            try profiles.write(profile)
            if profiles.currentName == name { profiles.markClean() }
        } catch {
            onLog(
                "monitor change: setup not stored under '\(name)': "
                    + "\(error)"
            )
        }
    }
}
