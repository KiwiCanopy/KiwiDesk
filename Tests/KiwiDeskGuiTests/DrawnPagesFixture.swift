import CoreGraphics

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Gaps & Borders, KiwiVision and Screens at their fullest, mounted
/// as Settings mounts them (#4152 ▸ lane 8c).
@MainActor
enum DrawnPagesFixture {
    static let lens = "Long writing afternoon"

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

    /// A live draft that fills the three pages: lenses enough to pass
    /// the strip's width, one with a titled app, three screens, one
    /// of them split, and a pin to a missing one.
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
}
