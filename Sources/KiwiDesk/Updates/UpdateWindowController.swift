import AppKit
import Combine
import KiwiDeskCore
import SwiftUI

/// Owns the update window for one offer (#1542): titled, not
/// tiled — it carries no `OwnWindowTiling` mark — not
/// miniaturizable, closable. The close (button, ⌘W, Escape) never
/// cancels a download (#4305), and is refused only while KiwiDesk
/// is about to quit.
@MainActor
final class UpdateWindowController: NSObject, NSWindowDelegate {
    let session: UpdateSession
    let offer: UpdateOffer
    private var window: NSWindow?
    private var phaseWatch: AnyCancellable?
    /// The window came into sight, however the user got to it.
    var onSeen: () -> Void = {}

    var isOpen: Bool { window?.isVisible ?? false }
    var isInSight: Bool {
        guard let window, window.isVisible else { return false }
        return window.occlusionState.contains(.visible)
    }

    init(offer: UpdateOffer, session: UpdateSession) {
        self.offer = offer
        self.session = session
        super.init()
    }

    /// Shows the window and brings KiwiDesk forward: the window
    /// finishes what the user began (gui-windows.md ▸ comes forward).
    func present() {
        let window = self.window ?? makeWindow()
        self.window = window
        if !window.isVisible { window.center() }
        NSApp.forceFront(window)
    }

    func hide() {
        window?.orderOut(nil)
    }

    func close() {
        phaseWatch = nil
        window?.delegate = nil
        window?.orderOut(nil)
        window = nil
    }

    /// Internal so a test takes the production window — its style
    /// mask is what the ruling is about.
    func makeWindow() -> NSWindow {
        let window = UpdateWindowChrome.window(
            offer: offer,
            mode: .offer(session)
        )
        window.delegate = self
        phaseWatch = session.$phase.sink { [weak window] phase in
            window?.standardWindowButton(.closeButton)?.isEnabled =
                phase.closes
        }
        session.announce = { [weak window] phase in
            Self.announce(phase, in: window)
        }
        return window
    }

    /// Speaks a phase Sparkle moved to on its own. The close
    /// button greys above where the close does nothing.
    private static func announce(
        _ phase: UpdateWindowPhase,
        in window: NSWindow?
    ) {
        guard let window, window.isVisible,
            let text = UpdateWindowFooter.announcement(phase)
        else { return }
        NSAccessibility.post(
            element: window,
            notification: .announcementRequested,
            userInfo: [
                .announcement: text,
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ]
        )
    }

    // MARK: - NSWindowDelegate

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        session.close()
        return false
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        if isInSight { onSeen() }
    }
}
