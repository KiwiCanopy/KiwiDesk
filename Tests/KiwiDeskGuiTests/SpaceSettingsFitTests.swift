import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The settings under a Space's row fit the 600 pt goal's column in
/// every catalog, whatever the layout (#4152 ▸ lane 8).
///
/// Main-actor spend: every layout's rows mounted at once, twice per
/// catalog.
@Suite("Space settings fit the goal's column (#4152)", .serialized)
@MainActor
struct SpaceSettingsFitTests {
    private static let layouts = LayoutMode.allCases

    @Test(
        "every layout's rows fit, followed or set",
        arguments: [false, true]
    )
    func rowsFit(set: Bool) {
        defer { LocalizationManager.shared.select("en") }
        for code in SpaceRowFitTests.codes {
            let model = LineupFixture.model()
            LocalizationManager.shared.select(code)
            for (index, mode) in Self.layouts.enumerated() {
                let space = SpaceID("s\(index)")
                model.config.spaces.append(space)
                model.config.spaceModes[space] = mode
                if set { Self.setAll(space, in: &model.config.settings) }
            }
            let width =
                SpaceRowFitTests.interior - 2 * SpaceRowFit.inset
            let size = SpaceRowFitTests.size(at: width) { _ in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Self.layouts.indices, id: \.self) { index in
                            SpaceOverrideRows(
                                model: model,
                                space: SpaceID("s\(index)"),
                                pendingResetAll: .constant(nil)
                            )
                        }
                    }
                }
            }
            #expect(size.height > 1500, "\(code) drew nothing")
            #expect(size.width <= width, "\(code): \(size.width)")
        }
    }

    /// Every layout's settings on one Space, so its rows are live and
    /// the part kept for other layouts is drawn.
    private static func setAll(
        _ space: SpaceID,
        in settings: inout TilingSettings
    ) {
        var bsp = BspOverride()
        bsp.strategy = .longestSide
        bsp.splitRatioH = 0.65
        bsp.splitRatioV = 0.65
        settings.bsp.override[space] = bsp
        var stack = StackOverride()
        stack.masterCount = 2
        stack.masterRatio = 0.65
        stack.masterOrientation = .horizontal
        stack.stackPosition = .bottom
        settings.stack.override[space] = stack
        var grid = GridOverride()
        grid.type = .dynamic
        grid.fillEmptyCells = true
        grid.splitDirection = .horizontal
        grid.columns = 10
        grid.rows = 10
        settings.grid.override[space] = grid
        var track = TrackOverride()
        track.axis = .vertical
        track.limit = 4
        settings.track.override[space] = track
        var monocle = MonocleOverride()
        monocle.orientation = .horizontal
        settings.monocle.override[space] = monocle
        var scrolling = ScrollingOverride()
        scrolling.slotSize = .points(1200)
        scrolling.anchor = .center
        scrolling.orientation = .horizontal
        settings.scrolling.override[space] = scrolling
        settings.gapsOverride[space] = settings.gapsGlobal
        settings.minWindowSizeOverride[space] = settings.minWindowSize(
            for: .bsp,
            in: nil
        )
        settings.maximize.setShareOverride(
            .points(1200),
            for: .width,
            in: space
        )
        settings.maximize.setShareOverride(
            .fraction(0.5),
            for: .height,
            in: space
        )
        settings.maximize.anchorOverride[space] = .inPlace
    }
}
