import AppKit
import KiwiDeskCore
import SwiftUI

/// What draws a user's running check: the window, or the popup
/// (#4305).
@MainActor
protocol UpdateCheckSurface: AnyObject {
    func present()
    func close()
}

/// "Checking for updates…" in the update window rather than
/// Sparkle's panel (#1849): an alert with a bar and one Cancel,
/// replaced by the offer or the up-to-date answer. Escape and ⌘W
/// cancel the check.
@MainActor
final class UpdateCheckingWindowController: NSObject, NSWindowDelegate,
    UpdateCheckSurface
{
    private let cancel: () -> Void
    private var window: NSWindow?

    init(cancel: @escaping () -> Void) {
        self.cancel = cancel
        super.init()
    }

    /// Brings it forward: the user asked for the check.
    func present() {
        let window = self.window ?? makeWindow()
        if !window.isVisible { window.center() }
        NSApp.forceFront(window)
    }

    /// Internal so a test takes the production window.
    func makeWindow() -> NSWindow {
        let window = UpdateWindowChrome.alertWindow(
            root: UpdateCheckingView { [weak self] in self?.cancelled() }
        )
        window.delegate = self
        self.window = window
        return window
    }

    /// Gives way to the answer, or to Sparkle's own alert.
    func close() {
        window?.delegate = nil
        window?.orderOut(nil)
        window = nil
    }

    /// The driver's slot is the only owner, and `cancel` empties
    /// it — so this controller outlives its own call.
    private func cancelled() {
        withExtendedLifetime(self) {
            close()
            cancel()
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        cancelled()
        return false
    }
}

/// The checking state's content: the alert layout with a bar under
/// the title, and Cancel.
struct UpdateCheckingView: View {
    let cancel: () -> Void

    var body: some View {
        UpdateAlertLayout(
            title: L("update.window.checking", "Checking for updates…")
        ) {
            ProgressView()
                .progressViewStyle(.linear)
        } buttons: {
            Button(L("update.window.cancel", "Cancel"), action: cancel)
                .buttonStyle(UpdateAlertButtonStyle(prominent: false))
                .keyboardShortcut(.cancelAction)
        }
    }
}
