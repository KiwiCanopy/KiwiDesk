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
        if let held, held.session.retry == .checking {
            if held.session.cancelRequested { return reply(.dismiss) }
            if held.offer.build == item.versionString {
                return held.session.refound(stage: stage, reply: reply)
            }
            // Another build waits behind the mark when the retrying
            // window was closed meanwhile (#4305).
            shows = isOpen(held)
        }
        // Held, a shown version stops Sparkle's scheduled checks with
        // no mark to say so, and the next version with it (#4342).
        if !userInitiated, UpdateWindowPhase(opening: stage) == .found,
            shownRecord?.holds(item.versionString) == true
        {
            return reply(.dismiss)
        }
        let session = UpdateSession(reply: reply, stage: stage)
        // The feed a parked offer came from may be days old (#3139).
        session.rechecksAtDownload = !userInitiated
        let held = makeOffer(
            for: item,
            session: session,
            inPopup: current?.isPopup == true
                || (userInitiated && checksFromIcon)
        )
        if userInitiated { checksFromIcon = false }
        shows = prompts.offerArrived(userInitiated: shows)
        replace(with: .offer(held), presenting: shows)
        if shows { offerSeen(held) }
        fetchOfferedNext(into: held.session)
    }

    func makeOffer(
        for item: SUAppcastItem,
        session: UpdateSession,
        inPopup: Bool
    ) -> HeldUpdateOffer {
        let offer = UpdateOffer.make(
            item: item,
            loaded: loadedItems,
            host: Bundle.main
        )
        let held = HeldUpdateOffer(
            offer: offer,
            session: session,
            surface: takesPopup(inPopup)
                ? makePopup(offer, session)
                : UpdateWindowController(offer: offer, session: session)
        )
        session.startCheck = { [weak self] in self?.startCheck() }
        session.hide = { [weak held] in held?.hide() }
        session.end = { [weak self] in self?.closeWindow() }
        session.onRetryQuit = { [weak self] in self?.onRetryQuit() }
        let relaunch = Self.relaunch(
            installing: item,
            loaded: loadedItems,
            host: Bundle.main
        )
        session.onStepChanged = { [weak self, weak held] in
            guard let held else { return }
            self?.stepChanged(of: held)
        }
        held.onSeen = { [weak self, weak held] in
            guard let held else { return }
            self?.offerSeen(held)
        }
        session.onInstalling = { [weak self, record = seenRecord] in
            record?.markSeen(item.versionString)
            var carried = relaunch
            carried.next = self?.offeredNext
            record?.markRelaunch(carried)
        }
        return held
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
        guard let held, !held.wasSeen, held.session.phase == .found
        else { return false }
        checksAtCycleEnd = true
        held.session.later()
        return true
    }

    /// Shows the offer: it got the user's attention.
    func presentWindow() {
        guard let held else { return }
        offerSeen(held)
        presents(.offer(held))
    }

    /// The offer is on screen: its dot goes, and this Mac has shown
    /// this version. The record comes first, since the policy's
    /// nudge re-renders from it.
    func offerSeen(_ held: HeldUpdateOffer) {
        held.wasSeen = true
        shownRecord?.mark(held.offer.build)
        prompts.offerGotAttention()
    }

    /// Whether an offer is on screen, which outranks What's new; one
    /// whose window is closed holds nothing back (#4305).
    var offerOpen: Bool { held.map(isOpen) ?? false }

    /// The held offer's step for the quick menu's row (#4305).
    var menuStep: UpdateMenuStep? {
        held.map { UpdateMenuStep($0.session.phase) }
    }

    /// The one place a step that waits on the user takes the mark
    /// while they cannot see it (#4305), whoever moved the phase.
    /// It never brings a window forward: a ready one's button takes
    /// Return, which someone typing elsewhere would press.
    func stepChanged(of held: HeldUpdateOffer) {
        if held.session.phase.needsUser, !isInSight(held) {
            prompts.offerNeedsAttention()
        }
        onMenuStepChanged()
    }

    /// Closes the offer, and only the offer.
    func closeWindow() {
        if held != nil { replace(with: nil) }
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
