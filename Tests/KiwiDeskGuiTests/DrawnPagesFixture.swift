import AppKit
import SwiftUI

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Gaps & Borders, KiwiVision and Screens at their fullest, mounted
/// as Settings mounts them (#4152 ▸ lane 8c).
@MainActor
enum DrawnPagesFixture {
    static let lens = "Long writing afternoon"

    /// The narrowest page column the goal leaves beside an
    /// always-visible scroll bar.
    static var column: CGFloat {
        SettingsShellWidth.goalColumn - LegacyScrollerGutter.width
    }

    /// A card's inside at that column.
    static var interior: CGFloat {
        column - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
    }

    static var codes: [String] {
        LocaleCatalog.availableLocales() + ["en"]
    }

    static let displays = [
        Display(
            id: DisplayID(900_831),
            name: "Built-in Retina Display",
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982)
        ),
        Display(
            id: DisplayID(900_832),
            name: "LG UltraFine Ergo Display (Left)",
            frame: CGRect(x: 1512, y: 0, width: 3840, height: 2160)
        ),
        Display(
            id: DisplayID(900_833),
            name: "Studio Display",
            frame: CGRect(x: 5352, y: 0, width: 1440, height: 2560)
        ),
    ]

    /// A live draft with every drawn part of the three pages in it:
    /// lenses enough to pass the strip's width, one with a titled app,
    /// three screens, one of them split, and a pin to a missing one.
    static func model() -> SettingsModel {
        let model = makeTestModel()
        let workspaces = model.core.state.workspaces
        for display in workspaces.allDisplays {
            model.core.state.workspaces.removeDisplay(display.id)
        }
        for display in displays {
            model.core.state.workspaces.upsertDisplay(display)
        }
        var config = GuiConfig()
        config.spaces = ["1", "2", "3", "4", "mail"]
        config.settings.gapsGlobal.outer.top = 24
        // Screen 2 split side by side; "mail" waits for a screen 4.
        config.settings.displayAreas = [
            "3/2": ScreenShares(
                ScreenSplit.whole(width: 3840, height: 2160)
                    .splitting(0, .sideBySide)!,
                width: 3840,
                height: 2160
            )
        ]
        config.spacePins = [
            "2": ScreenSlotKey(count: 3, number: 2)!,
            "mail": ScreenSlotKey(count: 4, number: 4)!,
        ]
        model.guiManaged = true
        model.config = config
        model.cleanConfig = config
        for name in ["Focus", "Review", lens, "Mail and calendar", "Music"] {
            model.addLens(named: name)
        }
        model.updateLens(lens) {
            $0.apps = ["com.apple.TextEdit", "com.apple.ScriptEditor2"]
            $0.titles = ["com.apple.TextEdit": ["Draft", "Notes"]]
            $0.keepFocus = true
            $0.overrides.maximize = .full
        }
        return model
    }

    /// The scroll view's document once `page` has settled in the
    /// narrowest column: a row too wide for the page widens it.
    static func document(_ page: some View) -> CGSize {
        let host = NSHostingController(
            rootView: page.frame(width: column, height: 900)
                .environmentObject(LocalizationManager.shared)
        )
        let window = NSWindow(contentViewController: host)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        for _ in 0..<5 {
            host.view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        return vertical(in: host.view)?.documentView?.frame.size ?? .zero
    }

    /// The page's own scroll view, never a strip's inside it.
    private static func vertical(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView { return scroll }
        return view.subviews.lazy.compactMap(vertical(in:)).first
    }

    static func natural(_ view: some View) -> CGFloat {
        NSHostingView(
            rootView: view.environmentObject(LocalizationManager.shared)
        ).fittingSize.width
    }
}
