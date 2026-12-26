import AppKit
import KiwiDeskCore

/// Quick menu update row and action (`AppUpdater`, #874).
extension StatusItemController {
    /// The row exists only while an update was FOUND — a scheduled
    /// one waiting behind the gentle reminder (#1013), the
    /// channel's own answer (#1536) or an offer KiwiDesk holds —
    /// and names that offer's step (#4305). Asking for a check is
    /// the Settings footer's; the menu says something only when
    /// there is something to say. One row, one action:
    /// `checkForUpdates`, which brings a held offer forward and
    /// re-reads the feed past a parked one not yet downloaded
    /// (#3139). A held offer past its question needs no check, so
    /// its row never greys.
    func makeUpdatesItem() -> NSMenuItem? {
        updatesRow = nil
        guard updatePending || updateFound || updateStep != nil
        else { return nil }
        let step = updateStep ?? .available
        let updates = NSMenuItem(
            title: Self.updatesTitle(for: step),
            action: #selector(checkForUpdates(_:)),
            keyEquivalent: ""
        )
        updates.target = self
        updates.image = NSImage(
            systemSymbolName: "arrow.down.circle.fill",
            accessibilityDescription: nil
        )
        updates.isEnabled =
            updater.canCheckForUpdates || step != .available
        updatesRow = updates
        return updates
    }

    static func updatesTitle(for step: UpdateMenuStep) -> String {
        switch step {
        case .available:
            return L("menu.update_available", "Update Available…")
        case .downloading(let percent?):
            return L(
                "menu.update_downloading_percent",
                "Downloading Update… %1$@",
                SettingsValueReadout.percent(Double(percent) / 100)
            )
        case .downloading(nil):
            return L("menu.update_downloading", "Downloading Update…")
        case .preparing:
            return L("menu.update_preparing", "Preparing Update…")
        case .ready:
            return L("menu.update_ready", "Update Ready to Install…")
        case .failed:
            return L("menu.update_failed", "Update Didn't Finish…")
        }
    }

    /// Retitles the open menu's row in place; the icon re-renders
    /// off the pending fact's own nudge.
    func updateStepChanged() {
        guard let updatesRow, let updateStep else { return }
        let title = Self.updatesTitle(for: updateStep)
        if updatesRow.title != title { updatesRow.title = title }
    }

    private var updateFound: Bool {
        if case .available = updater.updates.state { return true }
        return false
    }

    /// Triggers software update check via Sparkle updater.
    @objc func checkForUpdates(_ sender: NSMenuItem) {
        _ = updater.userCheck()
    }

    /// "What's New in X…" while a login launch left it waiting
    /// (#1542), in the updates row's shape: it exists only then.
    func makeWhatsNewItem() -> NSMenuItem? {
        guard let version = whatsNewWaiting else { return nil }
        let item = NSMenuItem(
            title: L(
                "menu.whats_new",
                "What's New in KiwiDesk %1$@…",
                version
            ),
            action: #selector(showWhatsNew(_:)),
            keyEquivalent: ""
        )
        item.target = self
        item.image = NSImage(
            systemSymbolName: "newspaper",
            accessibilityDescription: nil
        )
        item.isEnabled = true
        return item
    }

    @objc func showWhatsNew(_ sender: NSMenuItem) {
        updater.whatsNew?.show()
    }
}
