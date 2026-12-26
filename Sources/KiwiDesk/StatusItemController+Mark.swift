import AppKit
import KiwiDeskCore

/// What the orange mark says, and the Sync Paused… row
/// (#1013, #1542, #3088; `docs/design-decisions.md`).
extension StatusItemController {
    /// What the mark says, by rank: an update waiting, then a
    /// stopped sync, then the notes of one already installed
    /// (#1013, #3088, #1542).
    var markNarration: (label: String, tooltip: String)? {
        if updatePending { return updateNarration }
        if syncStopped {
            return (
                L("menu.status.sync_paused.a11y", "KiwiDesk (sync paused)"),
                L(
                    "menu.status.sync_paused.tooltip",
                    "%1$@ is paused — open the menu to see why.",
                    SyncText.label
                )
            )
        }
        guard let version = whatsNewWaiting else { return nil }
        return (
            L(
                "menu.status.whats_new.a11y",
                "KiwiDesk (what's new in %1$@)",
                version
            ),
            L(
                "menu.status.whats_new.tooltip",
                "KiwiDesk was updated — open the menu to see what's new."
            )
        )
    }

    /// The tooltip names what the click does, whatever the step.
    private var updateNarration: (label: String, tooltip: String) {
        let step = updateStepNarration
        guard clickOpensPopup else { return step }
        return (
            step.label,
            L(
                "menu.status.update_click.tooltip",
                "A KiwiDesk update is available — click to see "
                    + "what's new."
            )
        )
    }

    private var updateStepNarration: (label: String, tooltip: String) {
        switch updateStep {
        case .ready:
            return (
                L(
                    "menu.status.update_ready.a11y",
                    "KiwiDesk (update ready to install)"
                ),
                L(
                    "menu.status.update_ready.tooltip",
                    "A KiwiDesk update is ready — open the menu to "
                        + "install it."
                )
            )
        case .failed:
            return (
                L(
                    "menu.status.update_failed.a11y",
                    "KiwiDesk (update didn't finish)"
                ),
                L(
                    "menu.status.update_failed.tooltip",
                    "A KiwiDesk update didn't finish — open the menu "
                        + "to try again."
                )
            )
        default:
            return (
                L("menu.status.update.a11y", "KiwiDesk (update available)"),
                L(
                    "menu.status.update.tooltip",
                    "A KiwiDesk update is available — open the menu to "
                        + "download it."
                )
            )
        }
    }

    /// Whether the mark surfaces `status` as a stopped sync — the
    /// mark's own verdict, not Core's hold (#3088). A conflict copy
    /// and an unreachable folder keep syncing or wait; `.newerHere`
    /// is already a Config Issue.
    static func stopsSync(_ status: SyncStatus) -> Bool {
        switch status {
        case .newerOnAnotherMac, .changedOnBoth:
            return true
        case .off, .upToDate, .folderUnavailable, .conflictCopy,
            .newerHere:
            return false
        }
    }

    /// "Sync Paused…" while following has stopped (#3088), in the
    /// updates row's shape: it exists only then, and shows beside
    /// Update Available… when both hold (#3088 ruling).
    func makeSyncPausedItem() -> NSMenuItem? {
        guard syncStopped else { return nil }
        let item = NSMenuItem(
            title: L("menu.sync_paused", "Sync Paused…"),
            action: #selector(showSyncStatus(_:)),
            keyEquivalent: ""
        )
        item.target = self
        item.image = NSImage(
            systemSymbolName: "exclamationmark.arrow.triangle.2.circlepath",
            accessibilityDescription: nil
        )
        item.isEnabled = true
        return item
    }

    @objc func showSyncStatus(_ sender: NSMenuItem) {
        onShowSyncStatus()
    }

    /// The mark, on both channels and in ONE place (#1013).
    func applyMark(to button: NSStatusBarButton) {
        guard let mark = markNarration else { return }
        if let image = button.image {
            button.image = Self.badged(image)
        }
        button.setAccessibilityLabel(mark.label)
        button.toolTip = mark.tooltip
    }
}
