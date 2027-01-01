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

    /// Past Core's second raise after a move, 0.3 s on
    /// (`scheduleMoveSettle`).
    static let keysGrace: TimeInterval = 0.8

    /// Takes a lost keyboard back for a moment. The card that goes
    /// hands it to the app behind, and a window that enters or leaves
    /// the shown Space moves the focus (measured, macOS 27.3).
    func keepKeys() {
        keepsKeysFrom = JumpActs.uptime()
    }

    /// A press since that the overview did not hear is the user going
    /// elsewhere: a click on the menu bar, or ⌘Tab.
    var keepsKeys: Bool {
        guard let from = keepsKeysFrom,
            JumpActs.uptime() - from < Self.keysGrace
        else { return false }
        return lastInput() <= max(from, heardInput) + Self.inputSlack
    }

    /// The two clocks a press is read on differ by less.
    static let inputSlack: TimeInterval = 0.1

    /// When a key or a button last went down, in any app.
    static func lastInputNow() -> TimeInterval {
        let since = [CGEventType.leftMouseDown, .rightMouseDown, .keyDown]
            .map {
                CGEventSource.secondsSinceLastEventType(
                    .combinedSessionState,
                    eventType: $0
                )
            }
        return JumpActs.uptime() - (since.min() ?? 0)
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
/// one of the acts or KiwiDesk itself (`keepKeys`) brought forward.
extension SpaceOverviewController: NSWindowDelegate {
    func windowDidBecomeKey(_ notification: Notification) {
        // A ⌘ let go while another app held the keys sent nothing.
        guard let model = opening?.model else { return }
        model.noteModifiers(heldModifiers())
    }

    func windowDidResignKey(_ notification: Notification) {
        guard let opening,
            notification.object as? NSWindow === opening.keys
        else { return }
        guard
            keepsKeys || JumpActWatch.takesKeysBack(opening.model)
        else {
            return close()
        }
        let current = number
        handBack.present(opening.keys) { [weak self] in
            self?.number == current && self?.isOpen == true
        }
    }
}
