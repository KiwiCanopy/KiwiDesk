import AppKit
import KiwiDeskCore
import SwiftUI

/// The card that offers window pictures in the Space overview, once,
/// ahead of its first opening without them (#4528). Later the line at
/// the bottom and the overview's Settings card lead there.
@MainActor
final class SpaceOverviewPermission: NSObject, NSWindowDelegate {
    private let core: KiwiCore
    private(set) var window: NSWindow?
    private var open: () -> Void = {}

    // Seams.
    var defaults = AppDefaults.store
    var front: (NSWindow) -> Void = { NSApp.forceFront($0) }

    static let shownKey = "spaceOverviewShownPermissionCard"

    init(core: KiwiCore) { self.core = core }

    /// Whether the card stands in for the overview now: it is up, or it
    /// was never shown and macOS never asked. `open` opens the overview
    /// once the card is answered.
    func standsFirst(_ open: @escaping () -> Void) -> Bool {
        guard core.nextPicturePermissionStep == .request else { return false }
        self.open = open
        if let window {
            front(window)
            return true
        }
        guard !defaults.bool(forKey: Self.shownKey) else { return false }
        present()
        return true
    }

    private func present() {
        // As it is shown, so a quit under it asks no second time.
        defaults.set(true, forKey: Self.shownKey)
        let window = UpdateWindowChrome.alertWindow(
            root: SpaceOverviewPermissionView(
                allow: { [weak self] in self?.allow() },
                notNow: { [weak self] in self?.notNow() }
            )
        )
        window.title = SpaceOverviewPermissionView.title
        window.delegate = self
        self.window = window
        window.center()
        front(window)
    }

    func close() {
        window?.delegate = nil
        window?.orderOut(nil)
        window = nil
    }

    /// The overview would cover macOS's request, so it opens only
    /// where there is none.
    func allow() {
        close()
        if core.openPicturePermission() == .none { open() }
    }

    func notNow() {
        close()
        open()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        notNow()
        return false
    }
}

struct SpaceOverviewPermissionView: View {
    let allow: () -> Void
    let notNow: () -> Void
    @FocusState private var primaryFocused: Bool

    var body: some View {
        UpdateAlertLayout(title: Self.title) {
            Text(Self.why)
                .font(.system(size: 13))
                .foregroundStyle(SettingsTheme.ink2)
                .fixedSize(horizontal: false, vertical: true)
        } buttons: {
            Button(Self.allowTitle, action: allow)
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

    static var allowTitle: String {
        L("space_overview.permission.allow", "Allow…")
    }

    static var title: String {
        L(
            "space_overview.permission.offer.title",
            "Show live previews of your windows?"
        )
    }

    static var why: String {
        L(
            "space_overview.permission.offer.why",
            "Without live previews, the Space overview shows each "
                + "window's app icon and title. If you allow them, macOS "
                + "asks about recording your screen and audio, but "
                + "KiwiDesk records no audio. The previews last only "
                + "while the overview is open, and KiwiDesk never stores "
                + "or sends them."
        )
    }
}
