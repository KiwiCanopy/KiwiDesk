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
    /// (#3139).
    func makeUpdatesItem() -> NSMenuItem? {
        updatesRow = nil
        guard updatePending || updateFound || updateStep != nil
        else { return nil }
        let updates = NSMenuItem(
            title: updatesTitle,
            action: #selector(checkForUpdates(_:)),
            keyEquivalent: ""
        )
        updates.target = self
        updates.image = NSImage(
            systemSymbolName: "arrow.down.circle.fill",
            accessibilityDescription: nil
        )
        updates.isEnabled = updatesEnabled
        updatesRow = updates
        return updates
    }

    /// With no offer held, a row still up answers a check.
    private var updatesTitle: String {
        Self.updatesTitle(for: updateStep ?? .available)
    }

    /// A held offer only comes forward, and Sparkle still says it
    /// can check nothing while it hands one over.
    private var updatesEnabled: Bool {
        updater.canCheckForUpdates || updateStep != nil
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

    /// Follows the step on the open menu's row.
    func updateStepChanged() {
        guard let updatesRow else { return }
        if updatesRow.title != updatesTitle {
            updatesRow.title = updatesTitle
        }
        updatesRow.isEnabled = updatesEnabled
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
