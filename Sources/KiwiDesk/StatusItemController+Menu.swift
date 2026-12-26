import AppKit
import KiwiDeskCore

/// Status bar quick menu builder (#68 §3.10, #802).
extension StatusItemController {
    func menuWillOpen(_ menu: NSMenu) {
        menuIsOpen = true
        onMenuOpen()
    }

    func menuDidClose(_ menu: NSMenu) {
        menuIsOpen = false
        syncClick()
        onMenuClose()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems = false
        let phase = bootPhase

        var warnings: [NSMenuItem] = []
        // Never beside the paused row: no grant, no start (#2050).
        if tilingIdle, !warning {
            let start = NSMenuItem(
                title: L("common.start_tiling", "Start Tiling"),
                action: #selector(startTiling),
                keyEquivalent: ""
            )
            start.target = self
            start.image = symbol("play.fill")
            start.isEnabled = true
            warnings.append(start)
        }
        if warning {
            let paused = NSMenuItem(
                title: L(
                    "menu.accessibility_paused",
                    "Window Management Paused…"
                ),
                action: #selector(showAccessibilityHelp),
                keyEquivalent: ""
            )
            paused.target = self
            paused.image = symbol("exclamationmark.triangle.fill")
            paused.toolTip = L(
                "menu.accessibility_paused.tooltip",
                "Click to see how to resume tiling."
            )
            warnings.append(paused)
        }
        if case .scanning = phase {
            let status = NSMenuItem(
                title: Self.startingTitle(for: phase),
                action: nil,
                keyEquivalent: ""
            )
            status.isEnabled = false
            warnings.append(status)
            startingRow = status
        } else {
            startingRow = nil
        }
        if configError {
            let issues = NSMenuItem(
                title: L(
                    "menu.config_issues",
                    "Config Issues…"
                ),
                action: #selector(showConfigIssues),
                keyEquivalent: ""
            )
            issues.target = self
            issues.image = symbol("exclamationmark.triangle.fill")
            warnings.append(issues)
        }
        if !warnings.isEmpty {
            warnings.forEach(menu.addItem)
            menu.addItem(.separator())
        }

        // KiwiHub's one row is its Desktops side (#3470, #3485): the
        // menu keeps only rows that can show their key. Enabled
        // while KiwiDesk boots or waits for Start Tiling (#2309).
        let overview = NSMenuItem(
            // Names the hub, which the panel never draws (#3545);
            // a whole phrase, so each language keeps its order.
            title: L(
                "menu.desktop_overview_in_kiwihub",
                "Show Desktop overview in %1$@",
                L("kiwihub.name", "KiwiHub")
            ),
            action: #selector(openDesktopOverview(_:)),
            keyEquivalent: ""
        )
        overview.target = self
        overview.isEnabled = true
        overview.image = symbol(
            ShortcutsReferenceBuilder.sideSymbol(.desktops)
        )
        // The status menu is not the app's MainMenu, so its key
        // equivalent is active only while this menu is tracking;
        // its duplicate keyboard action is ignored below.
        if let combo = overviewComboProvider() {
            combo.applyMenuEquivalent(
                to: overview,
                layoutChar: LayoutKeyGlyph.char
            )
        }
        if showsOverviewProvider() { menu.addItem(overview) }
        if !tilingIdle, !warning, let tiling = makeTilingItem() {
            menu.addItem(tiling)
        }
        let settings = NSMenuItem(
            title: L("menu.settings", "Settings…"),
            action: #selector(openDashboard),
            keyEquivalent: ","
        )
        settings.target = self
        settings.image = symbol("gearshape")
        // The live global chord where one is bound (#1381); the
        // `⌘,` above is the app menu's, which fires only while a
        // KiwiDesk window is key.
        if let combo = settingsComboProvider() {
            combo.applyMenuEquivalent(
                to: settings,
                layoutChar: LayoutKeyGlyph.char
            )
        }
        menu.addItem(settings)

        menu.addItem(.separator())
        if let whatsNew = makeWhatsNewItem() {
            menu.addItem(whatsNew)
        }
        if let syncPaused = makeSyncPausedItem() {
            menu.addItem(syncPaused)
        }
        if let updates = makeUpdatesItem() {
            menu.addItem(updates)
        }
        let quit = NSMenuItem(
            title: L("menu.quit", "Quit KiwiDesk"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quit.image = symbol("power")
        menu.addItem(quit)
    }

    /// The count row's title, built on menu open and retitled per
    /// chunk while the menu is up: the boot count's one sentence
    /// (`BootCountText`, #2874), empty once boot is past the scan.
    static func startingTitle(for phase: BootPhase) -> String {
        BootCountText.line(for: phase) ?? ""
    }

    @objc private func openDashboard() {
        // Carbon owns a bound chord globally; AppKit's duplicate
        // keyDown is dropped — but `⌘,` has no Carbon twin, so its
        // keyDown is the row's only path (#1381).
        if KeyCombo.isCarbonTwin(
            of: settingsComboProvider(),
            event: menuKeyDown()
        ) {
            return
        }
        onOpenDashboard()
    }

    @objc private func openDesktopOverview(_ sender: NSMenuItem) {
        if KeyCombo.isCarbonTwin(
            of: overviewComboProvider(),
            event: menuKeyDown()
        ) {
            return
        }
        onOpenDesktopOverview()
    }

    @objc private func showConfigIssues() {
        onShowConfigIssues()
    }

    @objc private func startTiling() {
        onStartTiling()
    }

    @objc private func showAccessibilityHelp() {
        onShowAccessibilityHelp()
    }

}
