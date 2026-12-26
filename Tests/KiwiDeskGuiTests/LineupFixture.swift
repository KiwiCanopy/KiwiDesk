import CoreGraphics

@testable import KiwiDesk
@testable import KiwiDeskCore

/// One wide screen split side by side, Spaces 1 and 2 on its left
/// area and 3 on its right: two places for a lineup (#3821).
@MainActor
enum LineupFixture {
    static let wide = Display(
        id: DisplayID(900_821),
        name: "Wide",
        frame: CGRect(x: 0, y: 0, width: 3440, height: 1440)
    )
    static let left = ScreenSlotKey(count: 1, number: 1)!
    static let right = ScreenSlotKey(count: 1, number: 1, areaID: 1)!

    static func lineup(
        _ name: String,
        _ cells: [ScreenSlotKey: SpaceID] = [:],
        count: Int = 1,
        focus: ScreenSlotKey? = nil
    ) -> Lineup {
        Lineup(name: name, count: count, cells: cells, focus: focus)!
    }

    /// The draft's lineup rows, as the unsaved-changes list asks.
    static func rows(_ model: SettingsModel) -> [SettingsDiffRow] {
        SettingsValueReadout.rows(
            for: .spaces(.lineups),
            old: model.diffBaseline,
            new: model.config,
            lineupRenames: model.lineupRenames
        )
    }

    /// A live draft holding `lineups`, its baseline the same.
    static func model(
        _ lineups: [Lineup] = [],
        split: Bool = true
    ) -> SettingsModel {
        LocalizationManager.shared.select("en")
        let model = makeTestModel()
        let workspaces = model.core.state.workspaces
        for display in workspaces.allDisplays {
            model.core.state.workspaces.removeDisplay(display.id)
        }
        model.core.state.workspaces.upsertDisplay(wide)
        var config = GuiConfig()
        config.spaces = ["1", "2", "3"]
        config.spacePins = ["1": left, "2": left, "3": right]
        if split {
            config.settings.displayAreas = [
                "1/1": ScreenShares(
                    ScreenSplit.whole(width: 3440, height: 1440)
                        .splitting(0, .sideBySide)!,
                    width: 3440,
                    height: 1440
                )
            ]
        }
        config.lineups = lineups
        model.guiManaged = true
        model.config = config
        model.cleanConfig = config
        return model
    }
}

extension SettingsModel {
    /// Picks a choice of the Add Lineup menu, where it is offered.
    @discardableResult
    func addLineup(_ start: LineupStart) -> String? {
        lineupAddition(start).map { addLineup($0) }
    }
}
