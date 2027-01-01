import AppKit
import KiwiDeskCore

/// ⌘Q, ⌘H, ⌘W and ⌘M in the overview (#4528), through KiwiHub's own
/// doors and watch (#3951).
extension SpaceOverviewController {
    func wireActs(_ model: SpaceOverviewModel) {
        model.actDoors = .core(core) { [weak self, weak model] in
            if let model { self?.actWatch.start(model) }
        }
    }

    /// What `event` means. The opener's ⌘ still held counts for the
    /// acts, as in KiwiHub.
    static func key(
        for event: NSEvent,
        in model: SpaceOverviewModel
    ) -> SpaceOverviewKey? {
        let fresh = model.opener.fresh(event.modifierFlags)
        if let act = JumpAct.of(
            letter: JumpKey.letter(of: event),
            modifiers: fresh.union(
                event.modifierFlags.intersection(.command)
            )
        ) {
            return .act(act)
        }
        return SpaceOverviewKey.of(
            keyCode: event.keyCode,
            character: event.charactersIgnoringModifiers,
            fresh: fresh,
            searching: !model.query.isEmpty
        )
    }
}

/// Losing the keyboard closes it, as KiwiHub (#1875), save to an app
/// one of the acts brought forward.
extension SpaceOverviewController: NSWindowDelegate {
    func windowDidBecomeKey(_ notification: Notification) {
        // A ⌘ let go while another app held the keys sent nothing.
        guard let model = opening?.model, model.acts.tookKeys else { return }
        model.noteModifiers(heldModifiers())
    }

    func windowDidResignKey(_ notification: Notification) {
        guard let opening,
            notification.object as? NSWindow === opening.keys
        else { return }
        guard JumpActWatch.takesKeysBack(opening.model) else {
            return close()
        }
        let current = number
        handBack.present(opening.keys) { [weak self] in
            self?.number == current && self?.isOpen == true
        }
    }
}
