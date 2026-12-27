import AppKit

/// The popup under the menu bar icon (#4305): which surface draws
/// the held offer, by the door that asked for it.
extension UpdatePromptDriver: UpdatePopupChannel {
    var popupDoor: UpdatePopupDoor {
        get { popupHost.door }
        set { popupHost.door = newValue }
    }

    var popupOwed: Bool {
        guard prompts.updatePending, let held else { return false }
        return shownRecord?.holds(held.offer.build) == false
    }

    func openFromIcon() {
        guard let held else {
            if focusOpenWindow() { return }
            checksFromIcon = true
            return startCheck()
        }
        // An offer up in its window comes forward there.
        guard !isOpen(held), takesPopup(true) else {
            return presentInWindow(keepingPopup: true)
        }
        if held.surface is UpdatePopupOffer { return presentWindow() }
        held.move(to: makePopup(held.offer, held.session)) {
            presentWindow()
        }
    }

    func closeFromIcon() { popupHost.pressedAgain() }

    /// Whether what was `asked` for from the icon can hang there.
    func takesPopup(_ asked: Bool) -> Bool {
        asked && popupHost.hasPlace
    }

    /// The held offer in the update window: every door but the
    /// icon's, and *See all changes*. The popup, if it has it, goes.
    func presentInWindow(keepingPopup: Bool = false) {
        guard let held else { return }
        let stays = keepingPopup && isOpen(held)
        guard held.surface is UpdatePopupOffer, !stays else {
            return presentWindow()
        }
        held.move(
            to: UpdateWindowController(
                offer: held.offer,
                session: held.session
            )
        ) { presentWindow() }
    }

    func makePopup(
        _ offer: UpdateOffer,
        _ session: UpdateSession
    ) -> UpdatePopupOffer {
        let popup = UpdatePopupOffer(
            offer: offer,
            session: session,
            host: popupHost
        ) { [weak self] in self?.presentInWindow() }
        // Later before the download, as any other close, so the
        // scheduled checks go on (#4342).
        popup.onLost = { [weak self, weak session] in
            if let session, session.phase == .found {
                return session.later()
            }
            guard let self, let held else { return }
            stepChanged(of: held)
        }
        return popup
    }
}
