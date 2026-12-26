import AppKit
import KiwiDeskCore

/// The icon as the update popup's door (#4305).
extension StatusItemController {
    /// The popup takes the click only where the icon shows the
    /// update's own dot: a missing permission, Start Tiling, the
    /// boot and a config issue keep the menu, which says them.
    var clickOpensPopup: Bool {
        popupOwed && !warning && !tilingIdle && !starting && !configError
    }

    /// The button's own action, which fires only while the item
    /// carries no menu; a press through accessibility reaches it too.
    func wirePopupClick() {
        guard let button = anchorButton else { return }
        button.target = self
        button.action = #selector(iconPressed(_:))
        button.sendAction(on: [.leftMouseDown, .rightMouseDown])
    }

    @objc func iconPressed(_ sender: Any?) {
        updater.popup?.openFromIcon()
    }

    /// The popup counts as the menu for Core's reveal return
    /// (#2224).
    func makePopupDoor() -> UpdatePopupDoor {
        UpdatePopupDoor(
            anchor: { [weak self] in self?.iconFrame },
            present: { [weak self] in self?.presentPopup($0, $1) },
            onOpen: { [weak self] in self?.onMenuOpen() },
            onClose: { [weak self] in self?.onMenuClose() }
        )
    }

    /// The icon's frame in screen points, nil where it is on none.
    private var iconFrame: NSRect? {
        guard let button = anchorButton, let window = button.window
        else { return nil }
        let frame = window.convertToScreen(
            button.convert(button.bounds, to: nil)
        )
        let screens = NSScreen.screens.map(\.frame)
        return UpdatePopupFrame.screen(of: frame, among: screens) == nil
            ? nil : frame
    }
}
