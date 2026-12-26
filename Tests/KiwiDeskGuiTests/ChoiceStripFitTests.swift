import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Every `ChoiceStripRow` fits the narrowest card interior in every
/// shipped catalog (#3254 ▸ Ruling amendment 2026-11-13, #4152 ▸
/// lane 6): a stacked strip in the whole interior, one on the label
/// column in what that column leaves, a bar's less a drawer's inset.
/// It cannot see a padding added beside the insets read here, nor
/// Simple's own card widths.
///
/// Main-actor spend: one hosted strip per table and catalog.
@Suite("Choice strips fit (#3254, #4152)", .tags(.census))
@MainActor
struct ChoiceStripFitTests {
    private struct Table {
        let name: String
        let width: CGFloat
        let stacked: Bool
    }

    private static func table<Value: Hashable>(
        _ name: String,
        _ options: [(Value, String)],
        stacks: Bool? = nil
    ) -> Table {
        let row = ChoiceStripRow(
            label: name,
            selection: .constant(options[0].0),
            options: options.map { ($0.1, $0.0) },
            stacks: stacks
        )
        return Table(
            name: name,
            width: NSHostingView(rootView: row.strip).fittingSize.width,
            stacked: row.isStacked
        )
    }

    /// The bars' tables, by their `AppBarOptions` name.
    private static func barTables() -> [Table] {
        [
            table("edge", AppBarOptions.edge),
            table("alignment", AppBarOptions.alignment),
            table("backgroundStyle", AppBarOptions.backgroundStyle),
            table("backgroundFit", AppBarOptions.backgroundFit),
            table("activeIndicator", AppBarOptions.activeIndicator),
            table("inactiveContent", AppBarOptions.inactiveContent),
            table("visibility", AppBarOptions.visibility),
            table("pocketVisibility", AppBarOptions.pocketVisibility),
            table("itemLabel", AppBarOptions.itemLabel),
            table("revealStyle", AppBarOptions.revealStyle),
            table(
                "order",
                AppBarOptions.order,
                stacks: KiwiShelfCard.orderStacks
            ),
        ]
    }

    /// The tables a pop-up draws, which no width cuts.
    private static let menus: Set<String> = ["iconSource", "menuBarIcon"]

    @Test("every strip fits the narrowest card in every catalog")
    func stripsFit() {
        defer { LocalizationManager.shared.select("en") }
        let codes = LocaleCatalog.availableLocales() + ["en"]
        #expect(codes.count >= 11)
        let interior =
            SettingsShellWidth.goalColumn
            - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
        for code in codes {
            LocalizationManager.shared.select(code)
            let own = [
                Self.table(
                    "speed",
                    AnimationSpeedRow.options.map { ($0.value, $0.title) }
                ),
                Self.table(
                    "corners",
                    BordersCard.corners.map { ($0.value, $0.title) }
                ),
                Self.table(
                    "maximize",
                    KiwiVisionMaximizeRow.options
                        .map { ($0.value, $0.title) }
                ),
            ]
            let area = [BarShowRow.spaceBar, .appBar(.monocle)].map {
                Self.table("area", SettingsModel.screenShowOptions($0))
            }
            for table in own + area + Self.barTables() {
                // A bar strip may sit in a drawer, whose inset the
                // label column pays on the leading side.
                let inset =
                    own.contains { $0.name == table.name }
                    ? 0 : SettingsMetrics.dependentWellInset
                // `HStackLayout`'s own spacing in `SettingsRowShape`.
                let room =
                    table.stacked
                    ? interior - 2 * inset
                    : interior - inset - SettingsMetrics.labelColumn - 8
                #expect(table.width > 60, "\(table.name) measured nothing")
                #expect(
                    table.width <= room,
                    "\(code) \(table.name): \(table.width) in \(room)"
                )
            }
        }
    }

    /// A row's status shares its label's line (#4152 ▸ lane 6), so the
    /// two must fit it unwrapped with the `?` and the ↺'s slot.
    @Test("every label line fits with its longest status")
    func statusLinesFit() {
        defer { LocalizationManager.shared.select("en") }
        let interior =
            SettingsShellWidth.goalColumn
            - SettingsMetrics.paneInset * 2
            - SettingsMetrics.sectionPlateInset * 2
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            let model = FollowStatusFixture.model()
            model.config.settings.setAppBarVisibility(.hidden, in: .scrolling)
            let rows: [(String, ScopedBarValue)] = [
                (ShelfShowRow.showLabel, .spaceBarShow),
                (ShelfShowRow.showIn(.monocle), .appBarShow(.monocle)),
                (ShelfShowRow.showIn(.scrolling), .appBarShow(.scrolling)),
                (L("kiwishelf.edge.label", "Position"), .pocketEdge),
            ]
            for own in [false, true] {
                if own {
                    model.screenEdge(\.kiwishelf.pocketEdges, on: "1/1")
                        .wrappedValue = .left
                    model.screenShowBinding(.spaceBar, on: "1/1")
                        .wrappedValue = .hidden
                }
                for (label, value) in rows {
                    let row = ChoiceStripRow(
                        label: label,
                        selection: .constant(0),
                        options: [("", 0)],
                        help: "?",
                        status: model.followStatus(value, row: label)
                    )
                    let width = NSHostingView(rootView: row.labelLine)
                        .fittingSize.width
                    #expect(width > 80, "\(label) measured nothing")
                    #expect(
                        width <= interior,
                        "\(code) \(label): \(width) in \(interior)"
                    )
                }
            }
        }
    }

    @Test("every bar option table is measured or a pop-up's")
    func everyTableIsMeasured() throws {
        let source = try Self.flat("Components/Bars/AppBarOptions.swift")
        let declared = source.matches(of: /staticvar(\w+):\[\(/)
            .map { String($0.output.1) }
        #expect(declared.count > 8)
        let measured = Self.barTables().map(\.name)
        #expect(Set(declared) == Set(measured).union(Self.menus))
    }

    /// A strip built past the row gets an equal share of the column,
    /// which cuts its longest word unseen by the widths above.
    @Test("no bar row builds its strip by hand")
    func barRowsTakeTheRow() throws {
        let folder = Self.settings.appendingPathComponent("Components/Bars")
        var rows = 0
        for file in try SourceScan.censusSources(under: folder) {
            let source = try SourceScan.strippedSource(at: file)
            #expect(
                !source.contains("SegmentedPicker("),
                "\(file.lastPathComponent)"
            )
            rows += source.occurrences(of: "ChoiceStripRow(")
        }
        #expect(rows > 10)
        // The speed strip was cut the same way (#3254).
        let speed = try Self.flat("Components/Looks/AnimationSpeedRow.swift")
        #expect(speed.occurrences(of: "ChoiceStripRow(") == 1)
        #expect(!speed.contains("SegmentedPicker("))
        for card in [
            "GapsAndBorders/BordersCard", "KiwiVision/KiwiVisionMaximizeCard",
        ] {
            let source = try Self.flat("Components/\(card).swift")
            #expect(source.occurrences(of: "ChoiceStripRow(") == 1)
            #expect(!source.contains("SegmentedPicker("))
        }
    }

    @Test("the row stacks from three choices on, and hugs its words")
    func rowStacks() throws {
        func row(_ count: Int, stacks: Bool? = nil) -> Bool {
            ChoiceStripRow(
                label: "",
                selection: .constant(0),
                options: (0..<count).map { ("\($0)", $0) },
                stacks: stacks
            ).isStacked
        }
        #expect(!row(2))
        #expect(row(3))
        #expect(row(2, stacks: true))
        let source = try Self.flat("Components/Common/ChoiceStripRow.swift")
        #expect(
            source.contains("SettingsRowShape(alwaysStacks:isStacked){")
        )
        // The ↺ leaves with its press, so the strip takes the focus.
        #expect(
            source.contains(
                "}control:{strip.focused($stripFocused)"
                    + ".accessibilityFocused($stripSpoken)}"
            )
        )
        #expect(
            source.contains(
                "FollowStatusLabel(status:status)"
                    + "{stripFocused=truestripSpoken=true}"
            )
        )
        let label = try Self.flat("Components/Common/FollowStatus.swift")
        #expect(label.contains("Button{reset.action()onReset()}"))
        #expect(
            ChoiceStripRow(
                label: "",
                selection: .constant(0),
                options: [("0", 0), ("1", 1)],
                stacks: false,
                status: FollowStatus(words: "")
            ).isStacked
        )
        #expect(source.contains("reservesWeight:true,"))
        #expect(source.contains(".fixedSize()"))
        let shape = try Self.flat("Components/Common/SettingsRowShape.swift")
        #expect(shape.contains("letstacked=alwaysStacks"))
    }

    private static let settings = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk/Settings/")

    private static func flat(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: settings.appendingPathComponent(path)
        ).filter { !$0.isWhitespace }
    }
}
