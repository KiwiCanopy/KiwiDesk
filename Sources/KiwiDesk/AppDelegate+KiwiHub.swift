import AppKit
import KiwiDeskCore

/// KiwiHub's launch wiring: the panel, its hotkeys and the status
/// item's overview entry (#1875, #2246), split from
/// `applicationDidFinishLaunching` (#4018).
extension AppDelegate {
    func wireKiwiHub(_ statusItem: StatusItemController) {
        // Hotkey toggles the window switcher (#1875).
        let jumpPanel = JumpPanelController(core: core)
        self.jumpPanel = jumpPanel
        // Its Applications section reads a finished scan (#3704).
        InstalledApps.warm()
        // The Shortcuts side's bridge lands Settings on Shortcuts.
        jumpPanel.onEditShortcuts = { [weak self] in
            self?.openSettingsFromTour(at: .shortcuts)
        }
        statusItem.onOpenDesktopOverview = { [weak core] in
            core?.showKiwiHub(.desktops)
        }
        statusItem.showsOverviewProvider = { [weak core] in
            core?.kiwiHubSides.contains(.desktops) ?? true
        }
        // One slot, two readers: KiwiHub's side and its page.
        core.onClipboardChange = { [weak self, weak jumpPanel] in
            jumpPanel?.clipboardChanged()
            self?.dashboardIfCreated?.model.refreshClipboard()
        }
        jumpPanel.hold = { [weak self] in self?.coreHold ?? .running }
        // ⌃⌥J/K/L open KiwiHub on a side (#2246, #2265).
        core.uiBridge.onKiwihubShow = { [weak jumpPanel] side in
            jumpPanel?.toggle(side)
        }
        core.uiBridge.onKiwihubShowLastApp = { [weak jumpPanel] in
            jumpPanel?.toggleLastApp()
        }
        core.keys.onHyper = { [weak jumpPanel] in
            jumpPanel?.noteHyper($0)
        }
        // The overview's ⌃↩, taken ahead of macOS (#3761).
        core.keys.onKiwiHubFollow = { [weak jumpPanel] in
            jumpPanel?.deliverFollowChord()
        }
        // The app strip's ⇧⌘⇥, taken ahead of macOS (#3136).
        core.keys.onKiwiHubBack = { [weak jumpPanel] in
            jumpPanel?.deliverBackChord(repeated: $0)
        }
    }
}
