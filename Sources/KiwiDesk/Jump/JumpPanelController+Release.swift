import AppKit
import KiwiDeskCore

/// Letting go of the last-app shortcut picks (#3964): the panel
/// takes the keys at once and draws a beat later, so a quick press
/// switches without showing it.
extension JumpPanelController {
    static let drawDelay: TimeInterval = 0.15
    /// How long a let-go waits for a press made before it: the keys
    /// down now can run ahead of a hotkey still queued.
    static let settleDelay: TimeInterval = 0.02

    /// Open, or shown and waiting for its turn to come up: a second
    /// press can beat that turn.
    var isUp: Bool { isOpen || (arriving && !presence.leaving) }

    func wireRelease(_ model: JumpModel, _ panel: JumpPanel) {
        panel.onModifiers = { [weak self, weak model] in
            model?.noteModifiers($0)
            self?.checkRelease($0)
        }
        panel.onMouseDown = { [weak model] in
            // No row slides between the press and its release (#4539).
            model?.touched = true
            model?.stayOpen()
        }
        panel.isLate = { [weak model] in
            model?.release?.isLate($0, isKey: $1) == true
        }
    }

    /// Brings `panel` up a turn later, the keyboard with it. Where the
    /// shortcut is let go by then it picks and never takes the keys,
    /// so what is typed next reaches an app (#3964).
    func arrive(
        _ panel: JumpPanel,
        _ model: JumpModel,
        _ presence: PanelPresence
    ) {
        arriving = true
        handBack.present(panel) { [weak self, weak panel, presence] in
            guard let self, self.presence === presence else { return false }
            guard !presence.leaving, model.noteRelease(heldFlags()) else {
                arriving = false
                return !presence.leaving
            }
            after(Self.settleDelay) { [weak self, presence] in
                guard let self, self.presence === presence else { return }
                model.landRelease()
                arriving = false
                // A step in the beat kept it open: up after all.
                guard !presence.leaving, let panel else { return }
                refit(arriving: true)
                arrive(panel, model, presence)
            }
            return false
        }
    }

    /// Keeps `panel` unseen, then draws it where nothing was picked.
    func holdUndrawn(_ panel: JumpPanel, _ presence: PanelPresence) {
        presence.holdUndrawn(panel)
        after(Self.drawDelay) { [weak self, weak panel, presence] in
            guard let self, let panel, self.presence === presence
            else { return }
            checkRelease()
            // A let-go still settling draws only if it stays open.
            guard currentModel?.release?.letGo == true else {
                return presence.draw(panel)
            }
            after(Self.settleDelay) { presence.draw(panel) }
        }
    }

    /// Picks where the shortcut's keys are up: `flags` from an event,
    /// else what is down now, since a key let go before the panel had
    /// the keyboard sent it nothing.
    func checkRelease(_ flags: NSEvent.ModifierFlags? = nil) {
        guard isOpen, let model = currentModel,
            model.noteRelease(flags ?? heldFlags())
        else { return }
        after(Self.settleDelay) { [weak model] in model?.landRelease() }
    }

    /// Hyper's hold changed: the footer reads it, and the key coming
    /// up may be the let-go. One before the panel is up is kept for
    /// the check that follows.
    func noteHyper(_ phase: HyperPhase) {
        guard isUp, let model = currentModel else { return }
        model.hold.hyperHeld = phase == .held
        guard phase != .ended else { return }
        model.release?.noteHyper(down: phase == .held)
        checkRelease()
    }
}
