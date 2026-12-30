import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An open Settings draft beside a profile verb (#4360).
@MainActor
@Suite("A profile verb reaches the open draft (#4360)", .serialized)
struct ProfilesChangeDraftTests {
    private func seeded() throws -> (SettingsModel, KiwiCore) {
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        try core.persistProfile(named: "Other", modes: nil)
        try core.persistProfile(named: "Desk", modes: nil)
        let model = makeTestModel(core: core)
        model.reload()
        core.settingsLink.onProfilesChanged = { model.adoptProfilesChange($0) }
        return (model, core)
    }

    private func rename(_ core: KiwiCore, _ old: String, _ new: String) {
        let reply = core.execute(
            "rename_profile",
            args: [.string(old), .string(new)]
        )
        #expect(reply == .ok())
    }

    @Test("a live draft keeps its edits and can still be saved")
    func liveDraft() throws {
        let (model, core) = try seeded()
        model.config.settings.minWindowSizes = MinWindowSizes(all: 321)
        #expect(model.isDirty)
        rename(core, "Desk", "Studio")
        #expect(model.isDirty)
        #expect(model.config.settings.minWindowSizes.stack == 321)
        #expect(model.staleDraftReason == nil)
        #expect(model.profiles.names == ["Other", "Studio"])
        model.updateActiveProfile()
        let saved = try core.profiles.read(name: "Studio")
        #expect(saved.settings.minWindowSizes.stack == 321)
    }

    @Test("a draft of a stored profile follows its new name")
    func storedDraft() throws {
        let (model, core) = try seeded()
        model.target = .storedProfile("Other")
        model.reload()
        model.config.settings.minWindowSizes = MinWindowSizes(all: 321)
        rename(core, "Other", "Second")
        #expect(model.target == .storedProfile("Second"))
        #expect(model.reachPage == "Second")
        #expect(model.isDirty)
    }

    @Test("a staged look switch follows the new name")
    func stagedLook() throws {
        let (model, core) = try seeded()
        let follows = try #require(model.lookFollows["Other"] as Bool?)
        model.setLookFollows("Other", !follows)
        try #require(model.isDirty)
        rename(core, "Other", "Second")
        #expect(model.lookReachEdits == ["Second": !follows])
    }

    @Test("the window hands the change to its draft")
    func windowIsWired() throws {
        let (model, core) = try seeded()
        model.target = .storedProfile("Other")
        model.reload()
        let window = SettingsWindowController(model: model)
        core.settingsLink.onProfilesChanged = {
            window.adoptProfilesChange($0)
        }
        rename(core, "Other", "Second")
        #expect(model.target == .storedProfile("Second"))
    }

    @Test("a clean draft lists a copy at once")
    func copyListed() throws {
        let (model, core) = try seeded()
        core.execute(
            "copy_profile",
            args: [.string("Desk"), .string("Desk 2")]
        )
        #expect(model.profiles.names.contains("Desk 2"))
        #expect(!model.isDirty)
    }

    /// Its Save would write the old pins back over the claimed ones.
    @Test("a dirty draft takes the pins a claim put back")
    func claimedPins() throws {
        let (model, core) = try seeded()
        model.config.settings.minWindowSizes = MinWindowSizes(all: 321)
        let space = try #require(model.config.spaces.first)
        let screen = Display(
            id: DisplayID(1),
            name: "A",
            frame: CGRect(x: 0, y: 0, width: 100, height: 100)
        )
        core.state.workspaces.upsertDisplay(screen)
        core.spacePins = [space: screen.fingerprint]
        try #require(core.livePins != model.config.spacePins)
        model.adoptProfilesChange(.claimed)
        #expect(model.config.spacePins == core.livePins)
        #expect(model.cleanConfig.spacePins == core.livePins)
        #expect(model.isDirty)
    }

    @Test("the app routes the change to the draft")
    func wiring() throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/AppDelegate+DashboardAdopters.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(
            source.contains(
                "core.settingsLink.onProfilesChanged={[weakself]changein"
                    + "self?.dashboardIfCreated?.adoptProfilesChange("
                    + "change)}"
            )
        )
        // Unwired, the renames would never refuse (#4362).
        #expect(
            source.contains(
                "core.settingsLink.isDraftDirty={[weakself]in"
                    + "guardletdashboard=self?.dashboardIfCreatedelse{"
                    + "returnfalse}"
            )
        )
        // Text still being typed counts as an edit (#4365).
        #expect(
            source.contains(
                "dashboard.commitFocusedField()"
                    + "returndashboard.model.isDirty"
            )
        )
    }
}
