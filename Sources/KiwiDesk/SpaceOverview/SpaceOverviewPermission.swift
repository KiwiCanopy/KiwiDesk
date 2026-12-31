import AppKit
import KiwiDeskCore
import SwiftUI

/// The card that says why the Space overview needs Screen Recording
/// (#4528). macOS shows its own request once per app, so a later ask
/// sends the user to System Settings instead.
@MainActor
final class SpaceOverviewPermission: NSObject, NSWindowDelegate {
    private let core: KiwiCore
    private(set) var window: NSWindow?
    private var granted: () -> Void = {}

    // Seams.
    var access = ScreenCaptureAccess.live
    var defaults = AppDefaults.store
    var openSettings: () -> Void = { MacSettingRead.openPane(pane) }

    /// macOS cannot tell a refusal from never having asked.
    static let askedKey = "spaceOverviewAskedScreenRecording"
    static let pane = URL(
        string: "x-apple.systempreferences:"
            + "com.apple.preference.security?Privacy_ScreenCapture"
    )!

    init(core: KiwiCore) { self.core = core }

    var hasAsked: Bool { defaults.bool(forKey: Self.askedKey) }

    /// Shows the card; `granted` runs where Allow finds the permission
    /// given.
    func present(granted: @escaping () -> Void) {
        self.granted = granted
        close()
        let window = UpdateWindowChrome.alertWindow(
            root: SpaceOverviewPermissionView(
                hasAsked: hasAsked,
                allow: { [weak self] in self?.allow() },
                notNow: { [weak self] in self?.close() }
            )
        )
        window.title = SpaceOverviewPermissionView.title
        window.delegate = self
        self.window = window
        window.center()
        NSApp.forceFront(window)
    }

    func close() {
        window?.delegate = nil
        window?.orderOut(nil)
        window = nil
    }

    func allow() {
        let asked = hasAsked
        close()
        if access.isGranted() { return granted() }
        guard !asked else { return openSettings() }
        defaults.set(true, forKey: Self.askedKey)
        if access.request() { granted() }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        close()
        return false
    }
}

struct SpaceOverviewPermissionView: View {
    let hasAsked: Bool
    let allow: () -> Void
    let notNow: () -> Void
    @FocusState private var primaryFocused: Bool

    var body: some View {
        UpdateAlertLayout(title: Self.title) {
            Text(hasAsked ? Self.switchOn : Self.why)
                .font(.system(size: 13))
                .foregroundStyle(SettingsTheme.ink2)
                .fixedSize(horizontal: false, vertical: true)
        } buttons: {
            Button(
                hasAsked
                    ? L("common.open_system_settings", "Open System Settings")
                    : L("space_overview.permission.allow", "Allow…"),
                action: allow
            )
            .buttonStyle(UpdateAlertButtonStyle(prominent: true))
            .keyboardShortcut(.defaultAction)
            .focused($primaryFocused)
            Button(
                L("space_overview.permission.not_now", "Not Now"),
                action: notNow
            )
            .buttonStyle(UpdateAlertButtonStyle(prominent: false))
            .keyboardShortcut(.cancelAction)
        }
        .onAppear { primaryFocused = true }
    }

    static var title: String {
        L(
            "space_overview.permission.title",
            "The Space overview needs Screen Recording"
        )
    }

    static var why: String {
        L(
            "space_overview.permission.why",
            "macOS lets an app show pictures of your windows only once you "
                + "allow it. The pictures last only while the overview is "
                + "open, and KiwiDesk never stores or sends them."
        )
    }

    static var switchOn: String {
        L(
            "space_overview.permission.switch_on",
            "Switch KiwiDesk on in Privacy & Security ▸ Screen & System "
                + "Audio Recording. macOS may then ask you to quit and "
                + "reopen KiwiDesk."
        )
    }
}
