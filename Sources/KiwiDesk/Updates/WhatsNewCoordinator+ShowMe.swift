import AppKit

/// "Show me" and its trail (#2038), split from the coordinator at
/// the file ceiling.
extension WhatsNewCoordinator {
    /// The rows' "Show me": this coordinator's landing and hand-off.
    var spotlightShowMe: SpotlightShowMe {
        SpotlightShowMe(
            landing: { [weak self] in self?.landing($0) },
            show: { [weak self] in self?.showMe($0) }
        )
    }

    /// "Show me" (#2038 ruling ▸ handoff): What's new hides
    /// unanswered and Settings lands on the row, carrying the way
    /// back. A row this build cannot land on draws no link, so
    /// the guard is a net.
    func showMe(_ entry: UpdateNotesDigest.SpotlightEntry) {
        guard let window,
            let trail = WhatsNewTrail(
                spotlight: window.shown.digest?.spotlight ?? [],
                picked: entry,
                landing: landing,
                back: { [weak self, weak window] in
                    if let window { self?.front(window) }
                },
                dismiss: { [weak window] in window?.finish() },
                settingsClosed: { [weak self] in self?.settingsClosed() }
            )
        else { return }
        window.hide()
        showsInSettings(trail)
    }

    /// Settings closed on the trail: What's new comes back, unless
    /// an update offer is in front — it then waits, hidden, for
    /// the quick menu's row. A no-op unless a "Show me" hid it.
    func settingsClosed() {
        guard let window, window.hidden, !updateOfferOpen() else { return }
        front(window)
    }
}
