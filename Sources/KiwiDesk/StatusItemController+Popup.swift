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

    /// Hands the click to the popup while it is owed or open, else
    /// to the menu, which AppKit opens only while the item carries it.
    func syncClick() {
        guard !menuIsOpen, !handlingPress else { return }
        item.menu = clickOpensPopup || popupIsOpen ? nil : menu
    }

    func wirePress() {
        item.onPress = { [weak self] in self?.iconPressed() }
        item.onPressEnded = { [weak self] in
            guard let self, popupIsOpen else { return }
            updater.popup?.closeFromIcon()
        }
    }

    private func iconPressed() {
        handlingPress = true
        // An icon that opened something closes it, and does nothing
        // else with that press.
        if popupIsOpen {
            updater.popup?.closeFromIcon()
        } else {
            updater.popup?.openFromIcon()
        }
        handlingPress = false
        // The offer went to its window instead.
        if !popupIsOpen { item.setPopupShown(false) }
        syncClick()
    }

    /// The popup counts as the menu for Core's reveal return
    /// (#2224).
    func makePopupDoor() -> UpdatePopupDoor {
        UpdatePopupDoor(
            anchor: { [weak self] in self?.iconFrame },
            present: { [weak self] in self?.presentPopup($0, $1) },
            pressRuns: { [weak self] in self?.item.pressRuns ?? false },
            onOpen: { [weak self] in self?.popupOpened() },
            onClose: { [weak self] in self?.popupClosed() }
        )
    }

    private func popupOpened() {
        popupIsOpen = true
        syncClick()
        item.setPopupShown(true)
        onMenuOpen()
    }

    private func popupClosed() {
        popupIsOpen = false
        // Before the menu takes the click back.
        item.setPopupShown(false)
        syncClick()
        onMenuClose()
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
