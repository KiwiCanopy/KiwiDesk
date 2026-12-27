import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Every settings drawer is open in `EveryPageFitsTests` or measured
/// by a suite of its own (#4152). A drawer missing here would stay
/// shut in the walk with nothing to say so.
@Suite("Every drawer is measured open (#4152)", .tags(.census))
@MainActor
struct DrawerCoverTests {
    private enum Cover {
        /// A search hit inside it opens it (`SettingsPageWalk`).
        case walk
        /// Its scene's fixture has it open on arrival.
        case scene
        /// Another suite measures its rows.
        case suite(String)
    }

    /// By the drawer each site is built with.
    private static let covers: [String: Cover] = [
        "SettingsCatalog.general.generalAdvanced": .walk,
        "SettingsCatalog.shortcuts.modifierKeys": .walk,
        "SettingsCatalog.bars.kiwishelfDurations": .walk,
        "SettingsCatalog.bars.kiwishelfStyle": .walk,
        "SettingsCatalog.bars.kiwishelfMargins": .walk,
        "SettingsCatalog.bars.spaceBarTuning": .walk,
        // A behaviour card's options.
        "row.drawer": .walk,
        "SettingsCatalog.colors.colorsDrawer": .walk,
        "SettingsCatalog.colors.paletteShelf": .walk,
        "SettingsCatalog.colors.motionMore": .walk,
        "SettingsCatalog.layoutDefaults.minSizePerLayout": .walk,
        "SettingsCatalog.layoutDefaults.livePreview": .walk,
        "SettingsCatalog.profiles.knownSetups": .walk,
        "perEdge": .walk,
        "perAxis": .walk,
        "SettingsCatalog.shortcuts.luaBindings": .scene,
        "SettingsCatalog.shortcuts.desktopMoves": .scene,
        // The track shortcuts' own offer.
        "drawer": .scene,
        "SettingsCatalog.profiles.desktops": .scene,
        "SettingsCatalog.screens.screenFingerprints":
            .suite("DrawnPagesFitTests"),
        "SettingsCatalog.layoutDefaults.maximizeOtherShapes":
            .suite("MaximizeColumnFitTests"),
    ]

    @Test("every drawer has its cover")
    func everyDrawerIsCovered() throws {
        let root = SourceScan.repoRoot(from: #filePath)
        let pattern =
            /(?:SettingsDisclosure|SettingsCollapsibleSection)\(([A-Za-z.]+),/
        var found: [String] = []
        for file in try SourceScan.censusSources(
            under: root.appendingPathComponent("Sources/KiwiDesk")
        ) {
            let source = try SourceScan.strippedSource(at: file)
                .filter { !$0.isWhitespace }
            found += source.matches(of: pattern).map { String($0.1) }
        }
        #expect(found.sorted() == Self.covers.keys.sorted())
        for case .suite(let name) in Self.covers.values {
            let file = root.appendingPathComponent(
                "Tests/KiwiDeskGuiTests/\(name).swift"
            )
            #expect(FileManager.default.fileExists(atPath: file.path))
        }
    }

    /// The walk finds a drawer through a control inside it.
    @Test("the walk knows every drawer a page declares")
    func walkedDrawersAreKnown() {
        var counts: [SettingsDestination: Int] = [:]
        for page in SettingsDestination.allCases {
            let count = SettingsPageWalk.drawers(of: page).count
            if count > 0 { counts[page] = count }
        }
        #expect(
            counts == [
                .layoutDefaults: 2, .looks: 3, .gapsAndBorders: 3, .bars: 4,
                .profiles: 1, .shortcuts: 2, .mouseTrackpad: 1, .appRules: 1,
                .general: 1,
            ]
        )
    }
}
