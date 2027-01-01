import AppKit
import KiwiDeskCore

/// KiwiHub's half of ⌘Q, ⌘H, ⌘W and ⌘M (#3951); the rest is
/// `JumpActWatch`'s.
extension JumpPanelController {
    func wireActs(_ model: JumpModel) {
        model.actDoors = .core(core) { [weak self, weak model] in
            if let model { self?.actWatch.start(model) }
        }
        model.loadList = { [weak self] in
            guard let self else { return nil }
            let snapshot = core.jumpSnapshot(on: hubArea)
            return (snapshot, Self.appCandidates(snapshot))
        }
    }

    /// Takes the keyboard back where a press cost it.
    func takesKeysBack() -> Bool {
        guard isOpen, let panel, let model = currentModel,
            JumpActWatch.takesKeysBack(model)
        else { return false }
        handBack.present(panel) { [weak self] in self?.isOpen == true }
        return true
    }
}
