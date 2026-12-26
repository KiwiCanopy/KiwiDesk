import AppKit
import Sparkle

/// The driver's own-window plumbing (#1542): building the offer
/// from the loaded appcast and opening, showing and closing the
/// window the overrides route to.
extension UpdatePromptDriver {
    /// The found offer on a plain flag — Sparkle's state object
    /// cannot be built outside Sparkle, so the routing is tested
    /// through here.
    func showUpdateFound(
        _ item: SUAppcastItem,
        userInitiated: Bool,
        stage: SPUUserUpdateStage,
        reply: @escaping (SPUUserUpdateChoice) -> Void
    ) {
        var shows = userInitiated
        if let window, window.session.retry == .checking {
            if window.session.cancelRequested { return reply(.dismiss) }
            if window.offer.build == item.versionString {
                return window.session.refound(stage: stage, reply: reply)
            }
            // Another build waits behind the mark when the retrying
            // window was closed meanwhile (#4305).
            shows = isOpen(window)
        }
        let window = makeOffer(for: item, stage: stage, reply: reply)
        shows = prompts.offerArrived(userInitiated: shows)
        replace(with: .offer(window), presenting: shows)
        if shows { prompts.offerGotAttention() }
        fetchOfferedNext(into: window.session)
    }

    func makeOffer(
        for item: SUAppcastItem,
        stage: SPUUserUpdateStage,
        reply: @escaping (SPUUserUpdateChoice) -> Void
    ) -> UpdateWindowController {
        let session = UpdateSession(reply: reply, stage: stage)
        let window = UpdateWindowController(
            offer: UpdateOffer.make(
                item: item,
                loaded: loadedItems,
                host: Bundle.main
            ),
            session: session
        )
        session.startCheck = { [weak self] in self?.startCheck() }
        session.hide = { [weak window] in window?.hide() }
        session.end = { [weak self] in self?.closeWindow() }
        let relaunch = Self.relaunch(
            installing: item,
            loaded: loadedItems,
            host: Bundle.main
        )
        session.onStepChanged = { [weak self, weak window] in
            guard let window else { return }
            self?.stepChanged(of: window)
        }
        window.onSeen = { [weak self] in
            self?.prompts.offerGotAttention()
        }
        session.onInstalling = { [weak self, record = seenRecord] in
            record?.markSeen(item.versionString)
            var carried = relaunch
            carried.next = self?.offeredNext
            record?.markRelaunch(carried)
        }
        return window
    }

    /// "Next on my list" for the offer's tab and the relaunch.
    func fetchOfferedNext(into session: UpdateSession) {
        guard let fetchNext else { return }
        nextFetch = Task { [weak self] in
            let next = await fetchNext()
            guard !Task.isCancelled else { return }
            self?.offeredNext = next
            session.next = next?.current(at: Date())
        }
    }

    /// Answers a scheduled offer never shown Later, so the user's
    /// check that starts at the cycle's end reads the feed afresh
    /// (#3139). Only before its download: Sparkle resumes a
    /// downloaded or installing update without a fetch, and those
    /// open past `.found`. Every
    /// stage it drops must end Sparkle's cycle, or the flag waits.
    func dropParkedOffer() -> Bool {
        guard prompts.updatePending, let window,
            window.session.phase == .found
        else { return false }
        checksAtCycleEnd = true
        window.session.later()
        return true
    }

    /// Shows the offer: it got the user's attention.
    func presentWindow() {
        prompts.offerGotAttention()
        if let window { presents(.offer(window)) }
    }

    /// Whether an offer is on screen, which outranks What's new; one
    /// whose window is closed holds nothing back (#4305).
    var offerOpen: Bool { window.map(isOpen) ?? false }

    /// The held offer's step for the quick menu's row (#4305).
    var menuStep: UpdateMenuStep? {
        window.map { UpdateMenuStep($0.session.phase) }
    }

    /// The one place a step that waits on the user takes the mark
    /// while they cannot see it (#4305), whoever moved the phase.
    /// It never brings a window forward: a ready one's button takes
    /// Return, which someone typing elsewhere would press.
    private func stepChanged(of window: UpdateWindowController) {
        if window.session.phase.needsUser, !isInSight(window) {
            prompts.offerNeedsAttention()
        }
        onMenuStepChanged()
    }

    /// Closes the offer, and only the offer.
    func closeWindow() {
        if window != nil { replace(with: nil) }
    }

    /// What the relaunch narrates (#1667): the items the window
    /// merged, so "What's new" opens without waiting on the feed.
    static func relaunch(
        installing item: SUAppcastItem,
        loaded: [SUAppcastItem],
        host: Bundle
    ) -> WhatsNewRecord.Relaunch {
        WhatsNewRecord.Relaunch(
            version: item.versionString,
            since: host.object(forInfoDictionaryKey: "CFBundleVersion")
                as? String ?? "",
            items: (loaded + [item]).map {
                WhatsNewFeed.Item(
                    version: $0.versionString,
                    shown: $0.displayVersionString,
                    released: $0.date,
                    notes: $0.propertiesDictionary[ReleaseNotes.element]
                        as? String
                )
            }
        )
    }
}
