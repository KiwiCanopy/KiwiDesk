import AppKit
import os

/// The panel's key-window lifecycle: the field takes the keys with
/// the panel, and losing key closes it, save to an app ⌘Q, ⌘H or ⌘W
/// brought forward (#3951).
extension JumpPanelController: NSWindowDelegate {
    /// The field takes the keys whenever the panel does.
    func windowDidBecomeKey(_ notification: Notification) {
        currentModel?.requestFieldFocus()
        // A ⌘ let go while another app held the keys sent nothing.
        if currentModel?.acts.tookKeys == true {
            currentModel?.noteModifiers(NSEvent.modifierFlags)
        }
        // A turn later: a pick orders the panel out, which its own
        // order-in must not be cut short by.
        handBack.nextTurn { [weak self] in self?.checkRelease() }
    }

    func windowDidResignKey(_ notification: Notification) {
        if takesKeysBack() { return }
        jumpLog.log("KiwiDesk: jump resign key; open \(self.isOpen)")
        close()
    }

    /// Whether a pick arms the own-window handoff distrust: never
    /// for our own window, whose focus report the distrust eats.
    static func distrustsHandoff(pick pid: pid_t, own: pid_t) -> Bool {
        pid != own
    }
}
