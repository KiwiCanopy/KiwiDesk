import AppKit
import KiwiDeskCore
import SwiftUI

/// The popup's own key panel (#4305): it takes the keyboard without
/// activating KiwiDesk, since an activation raises an open Settings
/// window (#1875). ⌘ chords go by gui-windows.md's rule for a
/// non-activating key panel.
final class UpdatePopupPanel: NSPanel {
    var onCancel: () -> Void = {}
    /// Return, where SwiftUI leaves it: on macOS 27.3 a default
    /// button in a borderless panel did not take the key (#4305).
    var onReturn: () -> Void = {}

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) { onCancel() }

    override func keyDown(with event: NSEvent) {
        // Return and the keypad's Enter.
        guard [36, 76].contains(event.keyCode), !event.isARepeat,
            event.modifierFlags.isDisjoint(
                with: [.command, .control, .option, .shift]
            )
        else { return super.keyDown(with: event) }
        onReturn()
    }

    override func performClose(_ sender: Any?) { onCancel() }

    override func validateUserInterfaceItem(
        _ item: any NSValidatedUserInterfaceItem
    ) -> Bool {
        if item.action == #selector(NSWindow.performClose(_:)) {
            return true
        }
        return super.validateUserInterfaceItem(item)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard isKeyWindow, event.type == .keyDown,
            event.modifierFlags.contains(.command)
        else { return super.performKeyEquivalent(with: event) }
        return super.performKeyEquivalent(with: event)
            || MainMenu.performPanelChord(event)
            || MainMenu.holdsChord(event)
    }
}

/// The one popup panel, drawn by whichever update state owns it
/// (#4305): the check, then its offer, in place. A press elsewhere,
/// Escape and ⌘W ask the owner, which alone closes it: an update
/// being installed stays.
@MainActor
final class UpdatePopupHost: NSObject, NSWindowDelegate {
    var door = UpdatePopupDoor()
    private(set) var panel: UpdatePopupPanel?
    private weak var owner: AnyObject?
    private var dismiss: () -> Void = {}
    private var screenGone: () -> Void = {}
    private var outside: [Any] = []
    /// The icon the popup hangs from, and its screen: the last one
    /// seen while it is up, since a menu bar that hides again takes
    /// the icon off every screen.
    private var place: (icon: NSRect, screen: NSRect)?
    /// Seam for the frames of the screens attached.
    var screens: () -> [NSRect] = { NSScreen.screens.map(\.frame) }
    /// Seam for the live press monitors; a test drives the press
    /// instead, in screen points, and whether it was a plain left
    /// one. Two, since a global one never sees a press on KiwiDesk's
    /// own bars (#953).
    var addOutsideMonitors:
        (@escaping @MainActor (NSPoint, Bool) -> Void) -> [Any] = { press in
            let isPlain: (NSEvent) -> Bool = {
                $0.type == .leftMouseDown
                    && !$0.modifierFlags.contains(.control)
            }
            let presses: NSEvent.EventTypeMask = [
                .leftMouseDown, .rightMouseDown,
            ]
            let global = NSEvent.addGlobalMonitorForEvents(
                matching: presses
            ) { event in
                let plain = isPlain(event)
                MainActor.assumeIsolated {
                    press(NSEvent.mouseLocation, plain)
                }
            }
            let local = NSEvent.addLocalMonitorForEvents(
                matching: presses
            ) { event in
                let plain = isPlain(event)
                MainActor.assumeIsolated {
                    press(NSEvent.mouseLocation, plain)
                }
                return event
            }
            return [global, local].compactMap(\.self)
        }

    func isOpen(for owner: AnyObject) -> Bool {
        self.owner === owner && panel != nil
    }

    func window(for owner: AnyObject) -> NSWindow? {
        self.owner === owner ? panel : nil
    }

    /// Draws `root` for `owner`, taking the panel over from the
    /// state before it. `screenGone` takes it down where its screen
    /// was unplugged, which answers nothing for the user.
    func show<Root: View>(
        _ root: Root,
        height: CGFloat,
        for owner: AnyObject,
        onReturn: @escaping () -> Void = {},
        screenGone: @escaping () -> Void,
        dismiss: @escaping () -> Void
    ) {
        let isNew = panel == nil
        if isNew { place = currentPlace() }
        let panel = self.panel ?? makePanel()
        self.panel = panel
        self.owner = owner
        self.dismiss = dismiss
        self.screenGone = screenGone
        panel.onReturn = onReturn
        let hosting = NSHostingView(
            rootView: LocaleScopedRoot {
                // KiwiDesk's Reduce Motion, read at the show (#3252).
                root.environment(
                    \.kiwiDeskReduceMotion,
                    ReduceMotion.isOn
                )
            }
            .environmentObject(LocalizationManager.shared)
        )
        hosting.sizingOptions = []
        panel.contentView = hosting
        resize(to: height, for: owner)
        guard self.panel === panel else { return }
        door.present(panel) { [weak self, weak panel] in
            panel != nil && self?.panel === panel
        }
        guard isNew else { return }
        watchOutside()
        door.onOpen()
    }

    /// Grows or shrinks downwards, the icon's end staying put. A
    /// popup whose screen is gone closes instead.
    func resize(to height: CGFloat, for owner: AnyObject) {
        guard self.owner === owner, let panel else { return }
        place = currentPlace() ?? place
        guard let place else { return }
        guard screens().contains(place.screen) else { return screenGone() }
        panel.setFrame(
            UpdatePopupFrame.frame(
                under: place.icon,
                height: height,
                screen: place.screen
            ),
            display: true
        )
    }

    /// Takes the panel down for `owner`; no answer leaves with it,
    /// and a state that no longer owns it takes nothing down.
    func close(for owner: AnyObject) {
        guard self.owner === owner, let panel else { return }
        self.owner = nil
        self.panel = nil
        place = nil
        dismiss = {}
        screenGone = {}
        outside.forEach(NSEvent.removeMonitor)
        outside = []
        panel.delegate = nil
        panel.orderOut(nil)
        door.onClose()
    }

    /// Whether a popup can hang from the icon, or does already.
    var hasPlace: Bool {
        currentPlace() != nil
            || place.map { screens().contains($0.screen) } ?? false
    }

    private func currentPlace() -> (icon: NSRect, screen: NSRect)? {
        guard let icon = door.anchor(),
            let screen = UpdatePopupFrame.screen(
                of: icon,
                among: screens()
            )
        else { return nil }
        return (icon, screen)
    }

    private func watchOutside() {
        outside = addOutsideMonitors { [weak self] press, isPlain in
            guard let self, let panel,
                !NSMouseInRect(press, panel.frame, false)
            else { return }
            // The icon's own press closes it through `onPress`, so that
            // press opens nothing else. A highlighted icon gets no
            // left press, so that one closes it here.
            place = currentPlace() ?? place
            if let icon = place?.icon, NSMouseInRect(press, icon, false) {
                guard isPlain, door.pressRuns() else { return }
            }
            dismiss()
        }
    }

    /// What a press elsewhere does, for the icon's own press.
    func pressedAgain() { dismiss() }

    /// Internal so a test takes the production panel.
    func makePanel() -> UpdatePopupPanel {
        let panel = UpdatePopupPanel(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: UpdatePopupFrame.width,
                height: UpdatePopupFrame.maxHeight
            ),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        // Over the bars, where a menu would be.
        panel.level = .popUpMenu
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.animationBehavior =
            ReduceMotion.isOn ? .none : .utilityWindow
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.title = L("update.window.window_title", "KiwiDesk Update")
        panel.delegate = self
        panel.onCancel = { [weak self] in self?.dismiss() }
        return panel
    }

    /// A turn later: a window the offer moves to takes the keys
    /// before this panel has closed, and a dismiss then would answer
    /// Later for the offer in its new place.
    func windowDidResignKey(_ notification: Notification) {
        let left = panel
        DispatchQueue.main.async { [weak self] in
            guard let self, let left, panel === left, !left.isKeyWindow
            else { return }
            dismiss()
        }
    }
}
