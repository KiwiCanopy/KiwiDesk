import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A row the filter counts is a row a card draws (#4152), and the
/// action pickers keep what the page leaves out (#4233).
@Suite("Shortcuts filter: matches are drawn (#4152)", .tags(.census))
@MainActor
struct ShortcutsFilterDrawnTests {
    private static let layer = KeyLayer.defaultName

    private static func model() -> SettingsModel {
        let model = makeTestModel()
        model.config.spaces = [SpaceID("1"), SpaceID("2")]
        model.config.layers = [KeyLayer(name: layer)]
        return model
    }

    private static func expander(
        moves: Set<String> = []
    ) -> ShortcutsFamilyRows {
        ShortcutsFamilyRows(
            spaces: [SpaceID("1"), SpaceID("2")],
            icons: [:],
            desktops: .init(desktops: [1, 2], boundMoves: moves),
            resizeStep: 50,
            layerNames: [layer],
            currentLayer: layer
        )
    }

    private static func filter(
        _ text: String,
        _ expander: ShortcutsFamilyRows,
        hold: ShortcutsFilterHold = .init(),
        segment: ShortcutsSegment = .builtIn,
        model: SettingsModel
    ) -> ShortcutsFilter {
        hold.filter(
            text,
            layer: layer,
            segment: segment,
            words: .english,
            entries: ShortcutsFilterRows.of(
                model,
                expander: expander,
                bindings: model.shortcutsLayerBindings,
                layer: layer
            ).all
        )
    }

    /// The & follow rows draw under their plain twins' key.
    @Test("a match on a follow row alone is drawn")
    func everyMatchIsDrawn() {
        LocalizationManager.shared.select("en")
        let expander = Self.expander(
            moves: ["KiwiDesk.move_to_desktop_and_follow(2)"]
        )
        let left = Self.filter("follow", expander, model: Self.model())
        let lists = [
            ShortcutsRowOrder.moveWindowsAtRest,
            ShortcutsRowOrder.macosDesktopsMore,
        ]
        let drawn = lists.flatMap { left.shown($0) }
            .flatMap(expander.renderedRows(for:))
            .map(\.lua).filter(left.shows)
        // Two Spaces, the last screen and Desktop 2.
        #expect(drawn.count == 4)
        #expect(Set(drawn) == left.ids)
        #expect(left.parts == [.moveWindows, .macosDesktops])
    }

    @Test("every family row is listed under the key that mounts it")
    func rowsSitUnderTheirKey() {
        LocalizationManager.shared.select("en")
        let model = Self.model()
        let expander = Self.expander()
        let entries = ShortcutsFilterRows.of(
            model,
            expander: expander,
            bindings: [],
            layer: Self.layer
        ).all
        var seen = 0
        for entry in entries {
            guard let key = entry.key, expander.rows(for: key) != nil
            else { continue }
            seen += 1
            #expect(
                expander.renderedRows(for: key).contains {
                    $0.lua == entry.id
                },
                "\(entry.id)"
            )
        }
        #expect(seen > 40)
    }

    @Test("the switch cue is no match where its row is not drawn")
    func cueFollowsItsRow() {
        LocalizationManager.shared.select("en")
        let model = Self.model()
        for drives in [true, false] {
            model.canDriveDesktops = drives
            let left = Self.filter(
                "after a switch",
                Self.expander(),
                model: model
            )
            #expect(left.shows(.shortcuts(.desktopCue)) == drives)
            #expect(left.ids.isEmpty == !drives)
        }
    }

    /// A reload that keeps no id, as one onto another profile can.
    @Test("a reload under a filter brings in no row")
    func reloadIsNoAddition() {
        LocalizationManager.shared.select("en")
        let model = Self.model()
        let hold = ShortcutsFilterHold()
        func bindings() -> [KeyBinding] {
            ["Tea timer", "Coffee"].map {
                KeyBinding(kind: .custom, desc: $0)
            }
        }
        for _ in 0..<2 {
            let now = bindings()
            model.config.layers[0].bindings = now
            let left = Self.filter(
                "tea",
                Self.expander(),
                hold: hold,
                segment: .personal,
                model: model
            )
            #expect(left.ids == [now[0].id.uuidString])
        }
    }

    @Test("a reload bringing the first rows adds none, one added row joins")
    func firstRows() {
        LocalizationManager.shared.select("en")
        for (count, joins) in [(1, 1), (3, 0)] {
            let model = Self.model()
            let hold = ShortcutsFilterHold()
            func ask() -> ShortcutsFilter {
                Self.filter(
                    "zzz",
                    Self.expander(),
                    hold: hold,
                    segment: .personal,
                    model: model
                )
            }
            #expect(ask().ids.isEmpty)
            model.config.layers[0].bindings = (0..<count).map {
                KeyBinding(kind: .custom, desc: "Tea \($0)")
            }
            #expect(ask().ids.count == joins)
        }
    }

    @Test("the action pickers offer a move with no key of its own")
    func pickersKeepEveryMove() {
        let expander = Self.expander()
        #expect(
            expander.renderedRows(for: .shortcuts(.moveToDesktop)).isEmpty
        )
        #expect(expander.rows(for: .shortcuts(.moveToDesktop))?.count == 2)
        #expect(
            SequenceActionCatalog(expander: expander)
                .command(running: "KiwiDesk.move_to_desktop(2)") != nil
        )
    }

    /// A setting row whose reading the column misses wears its ⚠ in a
    /// slot too narrow for it.
    @Test("the profile column reads every setting row's reading")
    func columnReadsEverySetting() throws {
        let root = "Settings/Components/Keybindings/"
        let column = try SourceScan.stripComments(
            String(
                contentsOf: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/" + root + "ShortcutReachSlot.swift"
                    ),
                encoding: .utf8
            )
        )
        let gui = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/" + root)
        var readings: Set<String> = []
        for file in try SourceScan.censusSources(under: gui) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            for match in source.matches(of: /model\.(\w+Reach)\(/) {
                readings.insert(String(match.1))
            }
        }
        // A key's own and its trash's, a layer's strip and a
        // sequence's save.
        for other in [
            "keyReach", "keyRemovalReach", "layerReach",
            "carrySequenceReach",
        ] {
            #expect(readings.remove(other) != nil, "\(other)")
        }
        #expect(readings.count >= 5)
        for reading in readings {
            #expect(column.contains(reading + "("), "\(reading)")
        }
    }
}
