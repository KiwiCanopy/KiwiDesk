import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The page-wide layer pick (#3535 ▸ Ruling 3): a strip leading
/// Shortcuts and Mouse & Trackpad, drawn once a layer exists, whose pick the
/// gesture cards edit too; Restore Defaults on `default` alone; a
/// layer's rename and delete carry its gestures.
@Suite("Shortcuts layer strip (#3535)")
@MainActor
struct ShortcutsLayerStripTests {
    private let swipe = GestureKey(.swipe3, [.control, .option])

    /// One strip on both pages the layer scopes (#4152 ▸ lane 5a):
    /// the pick lives on `nav`, so it follows from page to page.
    @Test("the strip leads both pages, once a layer exists")
    func stripLeadsThePages() throws {
        let section = try squashed("Sections/ShortcutsSection.swift")
        #expect(
            section.contains(
                "VStack(spacing:0){ShortcutsLayerStrip(model:model)"
                    + "segmentControl(proxy)"
            )
        )
        let mouse = try squashed("Sections/MouseTrackpadSection.swift")
        #expect(
            mouse.contains(
                "VStack(spacing:0){ShortcutsLayerStrip(model:model)"
                    + ".arrivalStep(0)ScrollView{"
            )
        )
        let strip = try squashed("Sections/ShortcutsLayerStrip.swift")
        #expect(
            strip.contains(
                "ifShortcutsGates(config:model.config).layersExist"
                    + "{LayerStripEditor(model:model,selected:selection)"
            )
        )
        // One lifecycle for both, so neither loses a step alone.
        for page in [section, mouse] {
            #expect(
                page.occurrences(
                    of: ".editsPickedLayer(of:model,with:coordinator)"
                ) == 1
            )
            #expect(!page.contains("dropMissingShortcutsLayer("))
        }
        for step in [
            ".onAppear{model.dropMissingShortcutsLayer()"
                + "model.core.recheckHyperKey()"
                + "coordinator.holdHotkeys(of:model)}",
            ".onChange(of:model.config.layers.map(\\.name)){_,_in"
                + "model.dropMissingShortcutsLayer()}",
            ".onChange(of:model.target){_,_in"
                + "model.dropMissingShortcutsLayer()"
                + "coordinator.invalidate()}",
            ".onChange(of:model.nav.shortcutsLayerSelection){_,_in"
                + "coordinator.invalidate()}",
        ] {
            #expect(strip.contains(step), Comment(rawValue: step))
        }
    }

    @Test("a layer that left falls back to the default pick")
    func missingLayerDrops() {
        let model = makeTestModel()
        model.config.layers.append(KeyLayer(name: "Coding"))
        model.nav.shortcutsLayer = "Coding"
        model.dropMissingShortcutsLayer()
        #expect(model.nav.shortcutsLayer == "Coding")
        model.config.layers.removeLast()
        model.dropMissingShortcutsLayer()
        #expect(model.nav.shortcutsLayer == nil)
    }

    @Test("Restore Defaults is drawn on default alone")
    func restoreOnDefault() throws {
        let card = try squashed("Components/Gestures/GestureListCard.swift")
        #expect(
            card.contains(
                "ifmodel.gestureScope.isDefault{Button("
                    + "GestureListWords.restoreDefaults,action:restore)"
            )
        )
    }

    @Test("an empty layer says the gestures are off")
    func emptyLayerSays() throws {
        let part = try squashed("Sections/MouseTrackpadSection.swift")
        #expect(
            part.contains(
                "ifletempty=emptyLayer{Text(LayerScopeWords"
                    + ".noGestures(empty))"
            )
        )
        let coding = GestureSeedScope(shortcutBase: .standard, layer: "x")
        let off = GestureMap([swipe: .unbound])
        #expect(
            MouseTrackpadSection.emptyLayer(GestureMap(), scope: coding) == "x"
        )
        #expect(MouseTrackpadSection.emptyLayer(off, scope: coding) == "x")
        let bound = GestureMap([swipe: .bound(.family(.space))])
        #expect(MouseTrackpadSection.emptyLayer(bound, scope: coding) == nil)
        #expect(
            MouseTrackpadSection.emptyLayer(
                GestureMap(),
                scope: .defaultLayer(on: .standard)
            ) == nil
        )
    }

    @Test("what no layer owns says so, once a layer exists")
    func everyLayerNotes() throws {
        let card = try squashed(
            "Components/Gestures/GestureListCard+Natural.swift"
        )
        #expect(
            card.contains(
                "ifShortcutsGates(config:model.config).layersExist"
                    + "{Text(LayerScopeWords.everyLayer)"
            )
        )
        let keys = try squashed(
            "Components/Keybindings/ModifierKeysCard.swift"
        )
        #expect(
            keys.contains(
                "help:ShortcutsGates(config:model.config).layersExist"
                    + "?LayerScopeWords.everyLayer:nil"
            )
        )
    }

    @Test("the cards edit the picked layer's map")
    func cardsFollowThePick() {
        let model = makeTestModel()
        model.config.layers.append(KeyLayer(name: "Coding"))
        model.nav.shortcutsLayer = "Coding"
        model.config.gesture["default"] = GestureMap([
            swipe: .bound(.family(.space))
        ])
        #expect(model.gestureLayerMap[swipe] == nil)
        model.gestureLayerMap[swipe] = .bound(.family(.layout))
        #expect(model.gestureLayerMap[swipe] == .bound(.family(.layout)))
        #expect(model.config.gesture["Coding"][swipe] != nil)
        #expect(
            model.config.gesture["default"][swipe] == .bound(.family(.space))
        )
        #expect(
            model.gestureReachKey(swipe)
                == LayerGestureKey("Coding", swipe).spelling
        )
    }

    @Test("a layer's rename carries its gestures, its delete drops them")
    func layerEditsCarryGestures() {
        let model = makeTestModel()
        model.config.layers.append(KeyLayer(name: "Coding"))
        model.config.gesture["Coding"] = GestureMap([
            swipe: .bound(.family(.layout))
        ])
        model.renameLayer("Coding", to: "Code")
        #expect(model.config.gesture["Coding"].isEmpty)
        #expect(model.config.gesture["Code"][swipe] != nil)
        model.deleteLayer("Code", .everywhere)
        #expect(model.config.gesture["Code"].isEmpty)
    }

    @Test("a layer's rename and delete carry its rows' picks")
    func layerEditsCarryPicks() {
        let model = makeTestModel()
        model.config.layers.append(KeyLayer(name: "Coding"))
        let old = LayerGestureKey("Coding", swipe).spelling
        let new = LayerGestureKey("Code", swipe).spelling
        let other = swipe.spelling
        var edits = model.reachEdits
        edits.reach[.gesture] = [old: .listed(["Home"])]
        edits.removal[.gesture] = [old: .here, other: .here]
        model.reachEdits = edits
        model.renameLayer("Coding", to: "Code")
        #expect(model.reachEdits.reach[.gesture] == [new: .listed(["Home"])])
        #expect(
            model.reachEdits.removal[.gesture] == [new: .here, other: .here]
        )
        model.deleteLayer("Code", .everywhere)
        #expect(model.reachEdits.reach[.gesture]?.isEmpty != false)
        #expect(model.reachEdits.removal[.gesture] == [other: .here])
    }

    private func squashed(_ path: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
            .appendingPathComponent(path)
        let raw = try String(contentsOf: url, encoding: .utf8)
        #expect(!raw.isEmpty)
        return SourceScan.stripComments(raw)
            .split(whereSeparator: \.isWhitespace)
            .joined()
    }
}
