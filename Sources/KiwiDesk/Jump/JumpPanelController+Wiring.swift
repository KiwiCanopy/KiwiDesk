import AppKit
import KiwiDeskCore

/// What the panel and its model ask of the controller, one opening
/// at a time; each side's own doors are in its file.
extension JumpPanelController {
    func wire(_ model: JumpModel, _ panel: JumpPanel) {
        panel.onKey = { [weak model] in
            model?.handle($0, repeated: $1)
        }
        wireRelease(model, panel)
        panel.pickModifiers = { [weak model] in
            model?.pickModifiers($0) ?? $0
        }
        panel.onStepChord = { [weak model] in model?.latchOpener($0) }
        model.onPick = { [weak self] entry, pick in
            self?.pick(entry, pick)
        }
        // A refusal the panel already shows stays in the panel: a
        // beep where Refusal sound is on, and VoiceOver's words.
        model.onRefuse = { [weak self, weak model] spoken in
            self?.core.soundPanelRefusal()
            model?.onAnnounce(spoken)
        }
        // A ↩ chord that picks nothing: the system beep, never
        // the refusal sound (#2931 ▸ Ruling 4).
        model.onDeadKey = { NSSound.beep() }
        // Core answers at the press, from the panel's area.
        model.swapRefusal = { [weak self] entry in
            self?.core.listSwapRefusal(
                entry.target,
                on: self?.hubArea
            )
        }
        model.moveRefusal = { [weak self] entry in
            self?.core.listMoveHereRefusal(
                entry.target,
                on: self?.hubArea
            )
        }
        model.holds = { [weak self] in self?.core.jumpHolds($0) ?? true }
        wireApps(model)
        model.onClose = { [weak self] in
            self?.close()
        }
        model.onAnnounce = { [weak panel] text in
            guard let panel else { return }
            NSAccessibility.post(
                element: panel,
                notification: .announcementRequested,
                userInfo: [
                    .announcement: text,
                    .priority:
                        NSAccessibilityPriorityLevel.high.rawValue,
                ]
            )
        }
        // The next turn: the hosting view has not re-laid the new
        // results out in the setter's own.
        // The height follows the results at once, its top held: an
        // animated resize holds the run loop, which would hold the
        // next keystroke (#3570).
        model.onResultsChange = { [weak self] in
            DispatchQueue.main.async { self?.refit() }
        }
        model.onStripToggle = { [weak self] in
            DispatchQueue.main.async { self?.refit(animated: true) }
        }
        // Refit once the outgoing scope's fade stops laying it out.
        model.onScopeChange = { [weak self] in
            guard let self else { return }
            self.core.kiwiHubSideDidChange()  // the tap's hold (#3761)
            let delay =
                self.presence.reduceMotion
                ? 0 : JumpPanelView.scopeFade + 0.02
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                self.refit(animated: true)
            }
        }
        panel.scope = { [weak model] in model?.scope ?? .windows }
        panel.lineups = { [weak model] in
            model?.desktops?.state.stepsLineups ?? false
        }
        panel.undoes = { [weak model] in model?.clipboard?.undoes ?? false }
        panel.naming = { [weak model] in model?.isNaming ?? false }
        wireView(model)
        wireDesktops(model)
        wireShortcuts(model)
        wireClipboard(model)
    }
}
