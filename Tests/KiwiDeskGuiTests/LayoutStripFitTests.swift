import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Layout Defaults' strips are `ChoiceStripRow`s that fit the
/// narrowest card in every shipped catalog (#4152 ▸ lane 7), measured
/// from the card's own rows. It cannot see a padding added beside the
/// insets read here.
///
/// Main-actor spend: one hosted strip per row and catalog.
@Suite("Layout Defaults strips fit (#4152)", .tags(.census))
@MainActor
struct LayoutStripFitTests {
    private struct Strip {
        let key: LayoutKey
        let width: CGFloat
        let stacked: Bool
        /// Drawn in its parent's well.
        var inWell: Bool {
            SettingKey.layout(key).placement.wellParent != nil
        }
    }

    private static func strip<Value: Hashable>(
        _ key: LayoutKey,
        _ row: ChoiceStripRow<Value>
    ) -> Strip {
        Strip(
            key: key,
            width: NSHostingView(rootView: row.strip).fittingSize.width,
            stacked: row.isStacked
        )
    }

    private static func strips() -> [Strip] {
        let model = makeTestModel()
        let card = LayoutCard(model: model, mode: .bsp)
        var out = [
            strip(.bspStrategy, card.bspStrategyRow),
            strip(.stackMasterOrientation, card.masterOrientationRow),
            strip(.stackStackPosition, card.stackPositionRow),
            strip(.monocleOrientation, card.monocleOrientationRow),
            strip(.monocleHideStyle, card.monocleHideStyleRow),
            strip(.scrollingOrientation, card.scrollOrientationRow),
            strip(.gridType, card.gridTypeRow),
            strip(.gridSplitDirection, card.gridArrangeRow),
            strip(.trackAxis, card.trackArrangeRow),
            strip(.trackNewWindow, card.trackNewWindowRow),
            strip(
                .scrollingSlotSizeUnit,
                SlotSizeRows(
                    model: model,
                    size: .constant(.auto),
                    isVertical: false,
                    part: .unit,
                    space: nil
                ).unitStrip
            ),
        ]
        // Its words follow the scroll orientation.
        for orientation in ScrollingParams.Orientation.allCases {
            model.config.settings.scrolling.orientation = orientation
            out.append(strip(.scrollingAnchor, card.scrollAnchorRow))
            out.append(strip(.scrollingNewWindow, card.scrollNewWindowRow))
        }
        return out
    }

    @Test("every strip fits the narrowest card in every catalog")
    func stripsFit() {
        defer { LocalizationManager.shared.select("en") }
        let codes = LocaleCatalog.availableLocales() + ["en"]
        #expect(codes.count >= 11)
        let interior =
            SettingsShellWidth.narrowestColumn
            - LegacyScrollerGutter.width
            - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
        for code in codes {
            LocalizationManager.shared.select(code)
            for strip in Self.strips() {
                let inset =
                    strip.inWell ? SettingsMetrics.dependentWellInset * 2 : 0
                // `HStackLayout`'s own spacing in `SettingsRowShape`.
                let room =
                    interior - inset
                    - (strip.stacked ? 0 : SettingsMetrics.labelColumn + 8)
                #expect(strip.width > 60, "\(strip.key) measured nothing")
                #expect(
                    strip.width <= room,
                    "\(code) \(strip.key): \(strip.width) in \(room)"
                )
            }
        }
    }

    /// The three pairs every catalog fits beside their label; the rest
    /// stand under it, in every language alike.
    @Test("only the three short pairs share their label's line")
    func stacking() {
        LocalizationManager.shared.select("en")
        let beside = Self.strips().filter { !$0.stacked }.map(\.key)
        #expect(
            Set(beside) == [.scrollingSlotSizeUnit, .gridType, .trackAxis]
        )
    }

    /// A strip built past the row gets an equal share of the column,
    /// which cuts its longest word unseen by the widths above.
    @Test("no layout row builds its strip by hand")
    func rowsTakeTheRow() throws {
        let settings = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings/")
        let folder = settings.appendingPathComponent("Components/Layouts")
        var rows = 0
        for file in try SourceScan.censusSources(under: folder) {
            let source = try SourceScan.strippedSource(at: file)
            // The Custom… popover's unit strip has no row to fit.
            let own =
                file.lastPathComponent == "MaximizeCustomShare.swift" ? 1 : 0
            #expect(
                source.occurrences(of: "SegmentedPicker(") == own,
                "\(file.lastPathComponent)"
            )
            rows += source.occurrences(of: "ChoiceStripRow(")
        }
        #expect(rows == Set(Self.strips().map(\.key)).count - 1)
        let slot = try SourceScan.strippedSource(
            at: settings.appendingPathComponent(
                "Components/Common/SlotSizeRows.swift"
            )
        )
        #expect(!slot.contains("SegmentedPicker("))
        #expect(slot.occurrences(of: "ChoiceStripRow(") == 1)
    }
}
