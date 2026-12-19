import AppKit
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Save that writes gui.json reloads the config, and the reload
/// resets every Space's mode: the Save keeps each live mode it did
/// not edit (#3987), so a temporary layout survives it (#1179).
@Suite("A gui.json Save keeps the live modes (#3987)", .serialized)
@MainActor
struct SettingsSaveKeepsLiveModesTests {
    private static let kept = SpaceID("1")
    private static let edited = SpaceID("2")

    /// A core with two spaces under a saved profile that puts
    /// both on `.bsp`, and a model seeded from it.
    private func makeSeeded() throws -> (SettingsModel, KiwiCore) {
        let core = makeTestCore()
        try? core.guiConfigStore.save(GuiConfig())
        let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: frame,
                visibleFrame: frame
            )
        )
        let profile = Profile(
            name: "test-profile",
            monitorSets: [MonitorSet(monitors: ["A:100x100"])],
            spaces: [Self.kept, Self.edited],
            spaceModes: [Self.kept: .bsp, Self.edited: .bsp],
            settings: TilingSettings()
        )
        try core.profiles.save(profile)
        _ = core.execute(
            "load_profile",
            args: [.string("test-profile")]
        )
        let model = makeTestModel(core: core)
        model.reload()
        return (model, core)
    }

    private func savedMode(
        _ core: KiwiCore,
        _ space: SpaceID
    ) throws -> LayoutMode? {
        try core.profiles.read(name: "test-profile")
            .spaceModes[space]
    }

    /// A global edit, so the Save takes `saveGuiConfig`'s reload.
    private func editAGlobal(_ model: SettingsModel) {
        model.config.floatRules.append("com.example.x")
        #expect(model.globalsChanged)
    }

    @Test("The draft commit's reload keeps the temp")
    func draftCommitKeepsTheTemp() throws {
        let (model, core) = try makeSeeded()

        core.state.workspaces.setMode(Self.kept, .monocle)
        editAGlobal(model)

        model.updateActiveProfile()

        #expect(
            core.state.workspaces[Self.kept]?.mode == .monocle
        )
        #expect(try savedMode(core, Self.kept) == .bsp)
    }

    @Test("The globals-only Save keeps the temp")
    func saveGlobalsKeepsTheTemp() throws {
        let (model, core) = try makeSeeded()

        core.state.workspaces.setMode(Self.kept, .monocle)
        editAGlobal(model)

        model.saveGlobals(mergingLiveSpaces: true)

        #expect(
            core.state.workspaces[Self.kept]?.mode == .monocle
        )
        #expect(try savedMode(core, Self.kept) == .bsp)
    }

    /// The edited set is what the reload may still reset: where
    /// the profile write fails, an edited Space shows the file's
    /// mode again, while the temp beside it stays.
    @Test("A failed profile write leaves the edited Space to the file")
    func failedWriteLeavesTheEditToTheFile() throws {
        let (model, core) = try makeSeeded()
        core.onLog = { _ in }

        core.state.workspaces.setMode(Self.kept, .monocle)
        model.config.spaceModes[Self.edited] = .stack
        // A failed write drops the rule half; this global stays.
        model.config.scrollGesture.stepLength += 0.25
        #expect(model.globalsChanged)
        let folder = core.profiles.directory.path
        let files = FileManager.default
        try files.setAttributes(
            [.posixPermissions: 0o555],
            ofItemAtPath: folder
        )
        defer {
            try? files.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: folder
            )
        }

        model.updateActiveProfile()

        #expect(model.profileWarning != nil)
        #expect(try savedMode(core, Self.edited) == .bsp)
        #expect(core.state.workspaces[Self.edited]?.mode == .bsp)
        #expect(
            core.state.workspaces[Self.kept]?.mode == .monocle
        )
    }
}
