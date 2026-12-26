import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Fake menu-bar slot so this suite never registers a real
/// system status item (#565-class seam); the Gui convention is
/// a per-file fake, and `StatusItemSeamGuardTests` pins that
/// every test construction injects one.
@MainActor
private final class FakeStatusItem: StatusItemHandle {
    let button: NSStatusBarButton? = nil
    var menu: NSMenu?
    var onPress: () -> Void = {}
    var onPressEnded: () -> Void = {}
    var pressRuns: Bool { false }
    func setPopupShown(_ shown: Bool) {}
}

/// The quick menu's chord rows (#2309 ruling 8, #3485): KiwiHub's
/// one row is "Show Desktop overview in KiwiHub" — the Layout,
/// Switch Profile, KiwiVision, View Shortcuts and Open KiwiHub
/// rows are gone, since the menu keeps only rows that can show
/// their key — and the Settings row, each showing its live chord.
/// `.serialized` because `LocalizationManager` is a process-wide
/// singleton (titles are matched in English).
@Suite("Quick menu KiwiHub and Settings rows", .serialized)
@MainActor
struct QuickMenuHubRowTests {
    private func reset() {
        LocalizationManager.shared.select("en")
    }

    private func controller() -> StatusItemController {
        StatusItemController(item: FakeStatusItem())
    }

    private func press(
        _ keyCode: UInt16,
        _ modifiers: NSEvent.ModifierFlags
    ) -> NSEvent? {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: keyCode
        )
    }

    private func titles(_ controller: StatusItemController) -> [String] {
        let menu = NSMenu()
        controller.menuNeedsUpdate(menu)
        return menu.items.map(\.title)
    }

    /// Ruling 8: the switches move to KiwiHub's View side; the menu
    /// keeps its warnings, Settings, What's New, Updates and Quit.
    /// Open KiwiHub… left too: the menu keeps only rows that show a key.
    @Test("one KiwiHub row stands in for the switch rows")
    func hubRowReplacesSwitches() {
        reset()
        let rows = titles(controller())
        for gone in [
            "Layout", "Switch Profile", "KiwiVision", "View Shortcuts…",
            "Open KiwiHub…",
        ] {
            #expect(!rows.contains(gone), "\(gone) is back")
        }
        #expect(!rows.contains { $0.hasPrefix("Profile: ") })
        #expect(
            rows.filter { !$0.isEmpty } == [
                QuickMenuBuilders.hubRow, "Settings…", "Quit KiwiDesk",
            ]
        )
    }

    @Test("the row leaves with KiwiHub's Desktops side (#4166)")
    func hubRowLeaves() {
        reset()
        let controller = controller()
        controller.showsOverviewProvider = { false }
        #expect(
            titles(controller).filter { !$0.isEmpty }
                == ["Settings…", "Quit KiwiDesk"]
        )
    }

    /// Only the bound chord's own keyDown is Carbon's twin; Return
    /// on an arrow-picked row is the row's one firing (#2869).
    @Test("a click or Return opens the overview; the twin does not")
    func hubRowOpens() {
        reset()
        let controller = controller()
        controller.overviewComboProvider = {
            KeyCombo(keyCode: 37, modifiers: [.control, .option])
        }
        var opened = 0
        controller.onOpenDesktopOverview = { opened += 1 }
        func fire() {
            let menu = NSMenu()
            controller.menuNeedsUpdate(menu)
            let item = menu.items.first {
                $0.title == QuickMenuBuilders.hubRow
            }
            _ = item?.target?.perform(item?.action, with: item)
        }
        controller.menuKeyDown = { [self] in press(37, [.control, .option]) }
        fire()
        #expect(opened == 0, "Carbon already fired the chord")
        controller.menuKeyDown = { [self] in press(36, []) }
        fire()
        #expect(opened == 1, "Return on the picked row opens")
        // The chord's key under other modifiers is no twin.
        controller.menuKeyDown = { [self] in press(37, []) }
        fire()
        #expect(opened == 2, "the bare key is no twin")
        controller.menuKeyDown = { nil }
        fire()
        #expect(opened == 3)
    }

    @Test("the overview chord uses the native menu column")
    func hubNativeEquivalent() {
        reset()
        let controller = controller()
        controller.overviewComboProvider = {
            KeyCombo(
                keyCode: 37,
                modifiers: [.control, .option]
            )
        }
        let menu = NSMenu()

        controller.menuNeedsUpdate(menu)

        let item = menu.items.first { $0.title == QuickMenuBuilders.hubRow }
        #expect(item?.keyEquivalent == "l")
        #expect(item?.keyEquivalentModifierMask == [.control, .option])
        #expect(item?.attributedTitle == nil)
    }

    /// The Settings row shows the LIVE global chord where one is
    /// bound (#1381) and the app menu's `⌘,` otherwise — the
    /// only Settings chord the menu used to teach was the one
    /// that needs a KiwiDesk window key.
    @Test("settings row renders the bound global chord")
    func settingsNativeEquivalent() {
        reset()
        let controller = controller()
        var menu = NSMenu()
        controller.menuNeedsUpdate(menu)
        var item = menu.items.first { $0.title == "Settings…" }
        #expect(item?.keyEquivalent == ",")
        #expect(item?.keyEquivalentModifierMask == [.command])

        controller.settingsComboProvider = {
            KeyCombo(keyCode: 43, modifiers: [.control, .option])
        }
        menu = NSMenu()
        controller.menuNeedsUpdate(menu)
        item = menu.items.first { $0.title == "Settings…" }
        #expect(item?.keyEquivalent == ",")
        #expect(item?.keyEquivalentModifierMask == [.control, .option])
    }

    /// The action behind that row drops AppKit's duplicate keyDown
    /// only where a Carbon chord already fired — with `⌘,` alone
    /// the keyDown IS the row's path.
    @Test("settings action drops the keyDown twin of a bound chord")
    func settingsActionDropsCarbonTwin() {
        reset()
        let controller = controller()
        var opened = 0
        controller.onOpenDashboard = { opened += 1 }
        func fire() {
            let menu = NSMenu()
            controller.menuNeedsUpdate(menu)
            let item = menu.items.first { $0.title == "Settings…" }
            _ = item?.target?.perform(item?.action, with: item)
        }
        controller.menuKeyDown = { [self] in press(43, [.command]) }
        fire()
        #expect(opened == 1, "⌘, keyDown is the only path")
        controller.settingsComboProvider = {
            KeyCombo(keyCode: 43, modifiers: [.control, .option])
        }
        controller.menuKeyDown = { [self] in press(43, [.control, .option]) }
        fire()
        #expect(opened == 1, "Carbon already fired the bound chord")
        controller.menuKeyDown = { [self] in press(36, []) }
        fire()
        #expect(opened == 2, "Return on the picked row opens")
        // The chord's key under other modifiers is no twin.
        controller.menuKeyDown = { [self] in press(43, [.command]) }
        fire()
        #expect(opened == 3, "⌘, is no twin of ⌃⌥,")
        controller.menuKeyDown = { nil }
        fire()
        #expect(opened == 4, "a click still opens")
        // A sided chord draws nothing, so the row keeps ⌘, and its
        // keyDown is the row's own firing again.
        controller.settingsComboProvider = {
            KeyCombo.parse("rctrl+alt+comma")
        }
        controller.menuKeyDown = { [self] in press(43, [.command]) }
        fire()
        #expect(opened == 5, "⌘, opens beside a sided chord")
        // Either-side flags cannot tell a sided chord's press apart,
        // so its keyDown is never taken for Carbon's twin.
        controller.menuKeyDown = { [self] in press(43, [.control, .option]) }
        fire()
        #expect(opened == 6, "a sided chord's keyDown is no twin")
    }

    @Test("native column covers every special-key glyph")
    func shortcutsSpecialEquivalents() {
        reset()
        let specialCodes = (0...127).compactMap { value -> UInt32? in
            let code = UInt32(value)
            return ComboSymbols.specialKeyGlyph(code) == nil
                ? nil : code
        }
        #expect(!specialCodes.isEmpty)
        for code in specialCodes {
            let controller = controller()
            controller.overviewComboProvider = {
                KeyCombo(keyCode: code, modifiers: [.control])
            }
            let menu = NSMenu()

            controller.menuNeedsUpdate(menu)

            let item = menu.items.first {
                $0.title == QuickMenuBuilders.hubRow
            }
            #expect(
                item?.keyEquivalent.count == 1,
                "virtual key code \(code)"
            )
            #expect(
                item?.keyEquivalentModifierMask == [.control]
            )
        }
    }
}
