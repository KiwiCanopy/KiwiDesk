import AppKit
import KiwiDeskCore

/// Letting go of the last-app shortcut picks (#3964): the panel
/// takes the keys at once and draws a beat later, so a quick press
/// switches without showing it.
extension JumpPanelController {
    static let drawDelay: TimeInterval = 0.15

    /// Keeps `panel` unseen, then draws it where nothing was picked.
    func holdUndrawn(_ panel: JumpPanel, _ presence: PanelPresence) {
        presence.holdUndrawn(panel)
        afterDrawDelay { [weak self, weak panel, presence] in
            guard let self, let panel, self.presence === presence
            else { return }
            checkRelease()
            presence.draw(panel)
        }
    }

    /// Picks where the shortcut's keys are up: `flags` from an event,
    /// else what is down now, since a key let go before the panel had
    /// the keyboard sent it nothing.
    func checkRelease(_ flags: NSEvent.ModifierFlags? = nil) {
        guard isOpen else { return }
        currentModel?.noteRelease(
            flags ?? heldFlags(),
            hyperHeld: core.keys.hyperHold.isHeld
        )
    }
}
