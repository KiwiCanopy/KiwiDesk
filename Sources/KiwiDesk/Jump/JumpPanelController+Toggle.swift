import AppKit
import KiwiDeskCore

/// What a side's own shortcut does: open, close or switch (#2229).
extension JumpPanelController {
    /// A scope's own shortcut (#2229).
    func toggle(_ scope: JumpScope = .windows) {
        switch Self.toggleAction(
            showing: isOpen ? currentModel?.scope : nil,
            asked: scope
        ) {
        case .open: show(scope)
        case .close: close()
        case .switchScope:
            currentModel?.setScope(scope)
            currentModel?.latchOpener(NSEvent.modifierFlags)
        }
    }

    enum ToggleAction: Equatable { case open, close, switchScope }

    /// Closes the panel where it already shows the asked scope,
    /// switches where it shows the other, else opens on it.
    static func toggleAction(
        showing: JumpScope?,
        asked: JumpScope
    ) -> ToggleAction {
        guard let showing else { return .open }
        return showing == asked ? .close : .switchScope
    }
}
