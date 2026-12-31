import CoreFoundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The configurable resize step's GUI seam (#58): the catalog
/// authors `resize("x", ±step)` from the live setting, and import
/// classification matches a resize row of ANY magnitude by shape
/// (not the old byte-for-byte ±50), reading that magnitude back
/// into `resize.step`.
@MainActor
struct ResizeStepImportTests {
    private func customRow(_ lua: String) -> KeyBinding {
        KeyBinding(combo: "alt+h", lua: lua, kind: .custom)
    }

    private func config(luas: [String]) -> GuiConfig {
        var config = GuiConfig()
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: luas.map(customRow)
            )
        ]
        return config
    }

    private func config(lua: String) -> GuiConfig {
        config(luas: [lua])
    }

    @Test("The catalog authors Grow/Shrink from the given step")
    func catalogAuthorsFromStep() {
        let rows = KeybindingCatalog.resizeAndFloat(step: 75)
        #expect(rows[0].lua == "KiwiDesk.resize(\"x\", 75)")
        #expect(rows[1].lua == "KiwiDesk.resize(\"x\", -75)")
        #expect(rows[2].lua == "KiwiDesk.resize(\"y\", 75)")
        #expect(rows[3].lua == "KiwiDesk.resize(\"y\", -75)")
    }

    @Test("A non-default resize magnitude still classifies")
    func nonDefaultMagnitudeClassifies() {
        var config = config(lua: "KiwiDesk.resize(\"x\", -75)")
        KeybindingImportClassifier.classify(&config)
        let row = config.layers[0].bindings[0]
        // Old code demoted any non-±50 resize to Custom; now the
        // shape match upgrades it and keeps the canonical label.
        #expect(row.kind == .navigation)
        #expect(row.label == "Shrink width")
    }

    @Test("A load-for-edit never overwrites the step")
    func loadForEditKeepsStep() {
        // A resize row classifies but must not clobber the
        // authoritative setting (#58 review).
        var config = config(lua: "KiwiDesk.resize(\"x\", 120)")
        KeybindingImportClassifier.classify(&config)
        #expect(config.settings.resizeStep == 50)
        #expect(config.layers[0].bindings[0].kind == .navigation)
    }

    @Test("A non-resize or malformed row is not a resize shape")
    func shapeRejectsNonResize() {
        #expect(
            KeybindingCatalog.resizeLabel(
                from: "KiwiDesk.focus(\"left\")"
            ) == nil
        )
        // A zero delta is not a Grow or a Shrink.
        #expect(
            KeybindingCatalog.resizeLabel(
                from: "KiwiDesk.resize(\"x\", 0)"
            ) == nil
        )
        // The y axis classifies too (2-axis, #56).
        #expect(
            KeybindingCatalog.resizeLabel(
                from: "KiwiDesk.resize(\"y\", 50)"
            ) == "Grow height"
        )
        #expect(
            KeybindingCatalog.resizeLabel(
                from: "KiwiDesk.resize(\"y\", 0)"
            ) == nil
        )
    }
}
