import AppKit
import KiwiDeskCore
import SwiftUI

/// The update window's answer to a user's check that failed before
/// any update was offered (#3903): one plain line, OK and Try
/// Again. Sparkle waits on the acknowledgement until it closes;
/// Escape and ⌘W answer OK. Only a fetch failure
/// names the connection; any other cause draws the headline alone.
@MainActor
final class UpdateCheckFailedWindowController: NSObject,
    NSWindowDelegate
{
    /// The feed was out of reach (`UpdateCycleObserver
    /// .isFetchFailure`); internal so a test sees the verdict.
    let offline: Bool
    private let ok: () -> Void
    private let tryAgain: () -> Void
    private var window: NSWindow?

    init(
        offline: Bool,
        ok: @escaping () -> Void,
        tryAgain: @escaping () -> Void
    ) {
        self.offline = offline
        self.ok = ok
        self.tryAgain = tryAgain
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
            root: UpdateCheckFailedView(
                offline: offline,
                ok: { [weak self] in self?.answer(retrying: false) },
                tryAgain: { [weak self] in self?.answer(retrying: true) }
            )
        )
        window.delegate = self
        self.window = window
        return window
    }

    /// Closes without answering Sparkle — its session already
    /// ended or another window replaces this one.
    func close() {
        window?.delegate = nil
        window?.orderOut(nil)
        window = nil
    }

    /// The driver's slot is the only owner, and the answer empties
    /// it — so this controller outlives its own call.
    func answer(retrying: Bool) {
        withExtendedLifetime(self) {
            close()
            retrying ? tryAgain() : ok()
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        answer(retrying: false)
        return false
    }
}

/// The failed check's content: the alert layout with the failure
/// under the title, then Try Again and OK.
struct UpdateCheckFailedView: View {
    let offline: Bool
    let ok: () -> Void
    let tryAgain: () -> Void
    @FocusState private var primaryFocused: Bool

    /// Try Again on Return over OK on Escape, stacked the way a
    /// macOS alert stacks them (#3937).
    var body: some View {
        UpdateAlertLayout(title: Self.title) {
            if let detailText {
                Text(detailText)
                    .font(.system(size: 13))
                    .foregroundStyle(SettingsTheme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } buttons: {
            Button(
                L("update.window.try_again", "Try Again"),
                action: tryAgain
            )
            .buttonStyle(UpdateAlertButtonStyle(prominent: true))
            .keyboardShortcut(.defaultAction)
            .focused($primaryFocused)
            Button(L("update.window.ok", "OK"), action: ok)
                .buttonStyle(UpdateAlertButtonStyle(prominent: false))
                .keyboardShortcut(.cancelAction)
        }
        .onAppear { primaryFocused = true }
    }

    /// The line under the headline: the connection only for a fetch
    /// failure, nothing for any other cause.
    var detailText: String? { offline ? Self.detail : nil }

    static var title: String {
        L("update.window.check_failed", "Couldn't check for updates.")
    }

    static var detail: String {
        L(
            "update.window.check_failed_detail",
            "Check your connection and try again."
        )
    }
}
