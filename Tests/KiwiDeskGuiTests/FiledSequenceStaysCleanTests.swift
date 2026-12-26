import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Settings files a typed step it knows as a ready-made command on
/// every load, while the profiles' table reads the file as typed: a
/// sequence that runs the same is no unsaved change (#4294).
@Suite("a filed key sequence stays clean (#4294)", .serialized)
@MainActor
struct FiledSequenceStaysCleanTests {
    private static let typed = KeyBinding(
        combo: "v",
        lua: "KiwiDesk.focus_space(\"2\")",
        label: "Mine"
    )

    private static let sequence = KeyBinding(
        combo: "control+option+b",
        kind: .sequence,
        label: "Desk",
        steps: [typed]
    )

    private func profile(_ name: String) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1"), SpaceID("2")],
            spaceModes: [:],
            settings: TilingSettings()
        )
    }

    /// Work is loaded, Home stored; the shared layer holds `rows`.
    private func makeModel(_ rows: [KeyBinding]) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.layers = [KeyLayer(name: "default", bindings: rows)]
        try core.guiConfigStore.save(config)
        try core.profiles.save(profile("Work"))
        try core.profiles.write(profile("Home"))
        return reopened(core)
    }

    private func reopened(_ core: KiwiCore) -> SettingsModel {
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    /// The step's kind in the draft: not vacuous only once refiled.
    private func kind(_ model: SettingsModel) -> KeyBinding.Kind? {
        model.config.layers.first?.bindings.first?.steps?.first?.kind
    }

    private func stored(_ model: SettingsModel) -> KeyBinding? {
        model.core.guiConfigStore.load()?.layers.first?.bindings.first
    }

    @Test("a file holding the typed form opens clean, on either page")
    func typedFileOpensClean() throws {
        let model = try makeModel([Self.sequence])
        #expect(stored(model)?.steps?.first?.kind == .custom)
        #expect(kind(model) == .navigation)
        #expect(!model.isDirty)
        #expect(model.reachDiffRows().isEmpty)

        model.selectEditTarget("Home")
        #expect(kind(model) == .navigation)
        #expect(!model.isDirty)
        #expect(model.reachDiffRows().isEmpty)
    }

    @Test("one saved in Settings stays clean, reverted and reopened")
    func savedStaysClean() throws {
        let model = try makeModel([])
        model.config.layers[0].bindings = [Self.sequence]
        #expect(model.isDirty)
        model.updateActiveProfile()
        #expect(stored(model)?.steps?.count == 1)
        model.reload()
        #expect(kind(model) == .navigation)
        #expect(!model.isDirty)

        model.revert()
        #expect(!model.isDirty)
        model.dropDraftForQuit()
        #expect(!model.isDirty)

        let again = reopened(model.core)
        #expect(kind(again) == .navigation)
        #expect(!again.isDirty)
    }

    @Test("a stored page's own edit leaves the sequence shared")
    func storedPageKeepsItShared() throws {
        let model = try makeModel([Self.sequence])
        model.selectEditTarget("Home")
        model.config.settings.gapsGlobal.inner.horizontal += 7
        model.saveEditedProfile()
        #expect(model.profileWarning == nil)
        #expect(try model.core.profiles.read(name: "Home").layers == nil)
    }

    /// The page's sequence is read against the files in two places,
    /// the unsaved list and the shared rows a Save writes: one that
    /// missed the stored spelling would hand Work's own to everyone.
    @Test(
        "a profile's own typed sequence stays its own over an unrelated Save",
        arguments: [false, true]
    )
    func ownTypedSequenceStaysOwn(shadowing: Bool) throws {
        var shared = Self.sequence
        shared.label = "Shared"
        let rows = shadowing ? [shared] : []
        let model = try makeModel(rows)
        var work = try model.core.profiles.read(name: "Work")
        work.layers = KeyLayerOverride(
            layers: [KeyLayer(name: "default", bindings: [Self.sequence])]
        )
        try model.core.profiles.write(work)
        model.reload()
        #expect(kind(model) == .navigation)
        #expect(!model.isDirty)

        model.config.settings.gapsGlobal.inner.horizontal += 7
        #expect(model.reachDiffRows().isEmpty)
        model.updateActiveProfile()
        #expect(model.profileWarning == nil)
        let base = model.core.guiConfigStore.load()?.layers ?? []
        #expect(base.flatMap(\.sequences) == rows)
        let own = try model.core.profiles.read(name: "Work").layers?
            .resolved(onto: base)
        #expect(own?.first?.sequences == [Self.sequence])
        #expect(try model.core.profiles.read(name: "Home").layers == nil)
    }

    /// Work's file holds its own copy of a sequence the shared rows
    /// hold filed: an edit on Work's page lands in that copy, or the
    /// file would go on answering with the old one.
    @Test("an edit to a profile's typed copy lands in the profile")
    func typedCopyTakesItsEdit() throws {
        var filed = Self.sequence
        filed.steps?[0].kind = .navigation
        filed.steps?[0].label = "Filed"
        let model = try makeModel([filed])
        var work = try model.core.profiles.read(name: "Work")
        work.layers = KeyLayerOverride(
            layers: [KeyLayer(name: "default", bindings: [Self.sequence])]
        )
        try model.core.profiles.write(work)
        model.reload()
        #expect(!model.isDirty)

        let edit = "KiwiDesk.focus_space(\"1\")"
        model.config.layers[0].bindings[0].steps?[0].lua = edit
        model.updateActiveProfile()
        #expect(model.profileWarning == nil)
        let base = model.core.guiConfigStore.load()?.layers ?? []
        #expect(base.flatMap(\.sequences) == [filed])
        let own = try model.core.profiles.read(name: "Work").layers?
            .resolved(onto: base)
        #expect(own?.first?.sequences.first?.steps?.first?.lua == edit)
        #expect(own?.first?.sequences.count == 1)
    }

    @Test("an edited step is still a change, and is written")
    func editedStepIsAChange() throws {
        let model = try makeModel([Self.sequence])
        model.config.layers[0].bindings[0].steps?[0].lua =
            "KiwiDesk.focus_space(\"1\")"
        #expect(model.isDirty)
        #expect(!model.reachDiffRows().isEmpty)
        model.updateActiveProfile()
        #expect(
            stored(model)?.steps?.first?.lua == "KiwiDesk.focus_space(\"1\")"
        )
    }
}
