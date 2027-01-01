import CoreFoundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The configurable resize step's GUI seam (#58): the catalog
/// authors `resize("x", ±step)` from the live setting, and a load files
/// a resize under its row only where that row runs the same step. Any
/// other is listed as the Lua binding it is (#4456).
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

    private func classified(
        _ lua: String,
        kind: KeyBinding.Kind = .custom,
        step: CGFloat = 50
    ) -> (row: KeyBinding, step: CGFloat) {
        var config = config(lua: lua)
        config.layers[0].bindings[0].kind = kind
        config.settings.resizeStep = step
        KeybindingImportClassifier.classify(&config)
        return (config.layers[0].bindings[0], config.settings.resizeStep)
    }

    @Test("A resize of the current step is filed under its row")
    func currentStepIsFiled() {
        let row = classified("KiwiDesk.resize(\"x\", -75)", step: 75).row
        #expect(row.kind == .navigation)
        #expect(row.label == "Shrink width")
    }

    /// Filed before the step changed, or a plain Lua binding: either
    /// way no row draws it.
    @Test(
        "A resize of another step stays listed, and the step stays",
        arguments: [KeyBinding.Kind.custom, .navigation]
    )
    func otherStepIsListed(kind: KeyBinding.Kind) {
        let after = classified("KiwiDesk.resize(\"x\", 10)", kind: kind)
        #expect(ShortcutsGates.isLuaBinding(after.row))
        #expect(after.row.combo == "alt+h")
        #expect(after.step == 50)
    }

    @Test("A resize without a key runs nothing and is left alone")
    func keylessRowStays() {
        var config = config(lua: "KiwiDesk.resize(\"x\", 10)")
        config.layers[0].bindings[0].kind = .navigation
        config.layers[0].bindings[0].combo = ""
        KeybindingImportClassifier.classify(&config)
        #expect(config.layers[0].bindings[0].kind == .navigation)
    }

    @Test("The row being typed in stays as it is")
    func openRowStays() {
        var config = config(lua: "KiwiDesk.resize(\"x\", 10)")
        config.layers[0].bindings[0].kind = .navigation
        KeybindingImportClassifier.classify(
            &config,
            open: config.layers[0].bindings[0].id
        )
        #expect(config.layers[0].bindings[0].kind == .navigation)
    }

    @Test("An outside write under a changed step keeps both steps filed")
    func draftedStepKeepsBothFiled() {
        let model = makeTestModel(core: makeTestCore())
        var page = config(luas: [
            "KiwiDesk.resize(\"x\", 50)", "KiwiDesk.resize(\"x\", 60)",
            "KiwiDesk.resize(\"x\", 70)",
        ])
        model.cleanConfig = page
        page.settings.resizeStep = 60
        model.config = page
        model.fileShortcuts()
        for side in [model.config, model.cleanConfig] {
            #expect(
                side.layers[0].bindings.map(\.kind)
                    == [.navigation, .navigation, .custom]
            )
        }
    }

    @Test("A sequence's end key of another step is a Lua one too")
    func otherStepInASequence() {
        var config = config(luas: [])
        var sequence = KeyBinding.sequence(combo: "alt+k", label: "Size")
        sequence.steps = [
            customRow("KiwiDesk.resize(\"y\", 10)"),
            customRow("KiwiDesk.resize(\"y\", 50)"),
        ]
        config.layers[0].bindings = [sequence]
        KeybindingImportClassifier.classify(&config)
        #expect(
            config.layers[0].bindings[0].steps?.map(\.kind)
                == [.custom, .navigation]
        )
    }

    @Test("A non-resize or malformed row is not a resize shape")
    func shapeRejectsNonResize() {
        let isResize = KeybindingCatalog.isResize
        #expect(!isResize("KiwiDesk.focus(\"left\")"))
        // A zero delta is not a Grow or a Shrink.
        #expect(!isResize("KiwiDesk.resize(\"x\", 0)"))
        #expect(!isResize("KiwiDesk.resize(\"y\", step)"))
        // The y axis counts too (2-axis, #56).
        #expect(isResize("KiwiDesk.resize(\"y\", 50)"))
        #expect(isResize("KiwiDesk.resize(\"x\", -120)"))
    }
}
