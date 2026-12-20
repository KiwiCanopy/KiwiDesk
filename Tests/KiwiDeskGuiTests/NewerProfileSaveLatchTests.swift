import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A profile file a newer KiwiDesk wrote refuses the Save that would
/// write it before anything is applied (#3993). Locale pinned per body (#740).
@Suite("A Save onto a newer profile refuses up front (#3993)", .serialized)
@MainActor
struct NewerProfileSaveLatchTests {
    private static let refusal =
        "A newer KiwiDesk saved Desk.json, so this version "
        + "won't overwrite it. Update KiwiDesk to keep syncing."

    /// A model on the loaded profile `Desk`, with `Other` stored.
    private func makeModel() throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        core.onLog = { _ in }
        try core.guiConfigStore.save(GuiConfig())
        let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: frame,
                visibleFrame: frame
            )
        )
        for name in ["Other", "Desk"] {
            try core.profiles.save(
                Profile(
                    name: name,
                    monitorSets: [MonitorSet(monitors: ["A:100x100"])],
                    spaces: [SpaceID("1")],
                    spaceModes: [SpaceID("1"): .bsp],
                    settings: TilingSettings()
                )
            )
        }
        _ = core.execute("load_profile", args: [.string("Desk")])
        let model = makeTestModel(core: core)
        model.reload()
        #expect(model.activeProfile == "Desk")
        return model
    }

    private func file(_ name: String, _ model: SettingsModel) throws -> URL {
        try model.core.profiles.fileURL(name: name)
    }

    private func makeNewer(_ name: String, _ model: SettingsModel) throws {
        let file = try file(name, model)
        var root = try #require(
            try JSONSerialization.jsonObject(
                with: Data(contentsOf: file)
            ) as? [String: Any]
        )
        root["format"] = Profile.currentFormat + 1
        try JSONSerialization.data(withJSONObject: root)
            .write(to: file)
    }

    private func edit(_ model: SettingsModel) -> CGFloat {
        let live = model.core.tiler.settings.gapsGlobal.inner.horizontal
        model.config.settings.gapsGlobal.inner.horizontal = live + 7
        model.config.floatRules.append("com.example.x")
        #expect(model.isDirty)
        return live
    }

    @Test("a newer loaded profile greys Save and says why")
    func newerProfileGreysSave() throws {
        let model = try makeModel()
        _ = edit(model)
        #expect(model.primarySaveAction == .updateActiveProfile)
        #expect(model.activeSaveLatch == nil)

        try makeNewer("Desk", model)
        model.refreshProfiles()

        #expect(model.activeSaveLatch?.artifact == .profiles)
        #expect(!model.primarySaveEnabled)
        #expect(model.primarySaveBlockedReason == Self.refusal)
    }

    /// The file lands after the refresh: the door reads it itself.
    @Test("the Save applies nothing and keeps the draft")
    func saveAppliesNothing() throws {
        let model = try makeModel()
        let live = edit(model)
        try makeNewer("Desk", model)
        let sidecar = try Data(
            contentsOf: model.core.guiConfigStore.url
        )

        model.updateActiveProfile()

        #expect(model.isDirty)
        #expect(model.config.floatRules.contains("com.example.x"))
        #expect(
            model.core.tiler.settings.gapsGlobal.inner.horizontal == live
        )
        #expect(model.profileWarning == Self.refusal)
        #expect(
            try Data(contentsOf: model.core.guiConfigStore.url) == sidecar
        )
    }

    @Test("the primary Save reads the profile again at the press")
    func primarySaveReadsAgain() throws {
        let model = try makeModel()
        let live = edit(model)
        try makeNewer("Desk", model)
        #expect(model.activeSaveLatch == nil)

        model.performPrimarySave()

        #expect(model.activeSaveLatch?.artifact == .profiles)
        #expect(model.isDirty)
        #expect(
            model.core.tiler.settings.gapsGlobal.inner.horizontal == live
        )
    }

    @Test("a stored profile's Save reads its own file")
    func storedSaveRefuses() throws {
        let model = try makeModel()
        model.selectEditTarget("Other")
        #expect(model.editingProfile == "Other")
        _ = edit(model)
        // The loaded profile's file is no concern of this Save.
        try makeNewer("Desk", model)
        model.refreshProfiles()
        #expect(model.activeSaveLatch == nil)
        try makeNewer("Other", model)
        let sidecar = try Data(
            contentsOf: model.core.guiConfigStore.url
        )

        model.saveEditedProfile()

        #expect(
            model.profileWarning
                == Self.refusal.replacingOccurrences(
                    of: "Desk.json",
                    with: "Other.json"
                )
        )
        #expect(model.isDirty)
        #expect(
            try Data(contentsOf: model.core.guiConfigStore.url) == sidecar
        )
        model.refreshProfiles()
        #expect(model.activeSaveLatch?.fileName == "Other.json")
    }

    @Test("Save as New goes ahead past a newer loaded profile")
    func saveAsNewGoesAhead() throws {
        let model = try makeModel()
        _ = edit(model)
        try makeNewer("Desk", model)

        model.saveAsNewProfile(named: "Fresh")

        #expect(model.core.profiles.list().contains("Fresh"))
        #expect(model.activeProfile == "Fresh")
    }

    /// Paused, the Save writes `gui.json` alone (#516).
    @Test("a globals-only Save is not latched by the profile")
    func globalsOnlyIsNotLatched() throws {
        let model = try makeModel()
        model.coreHold = .permissionMissing
        model.config.floatRules.append("com.example.x")
        #expect(model.primarySaveAction == .saveGlobalsOnly)
        try makeNewer("Desk", model)
        model.refreshProfiles()

        #expect(model.profileLatch != nil)
        #expect(model.activeSaveLatch == nil)
        #expect(model.primarySaveEnabled)
    }
}
