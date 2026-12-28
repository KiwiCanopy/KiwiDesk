import AppKit
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The header holds the latest act's failure: an act that works takes
/// an older act's sentence away (#4391). `SaveWarningTests` holds
/// Save, Revert and Adopt. Main-actor spend: one model a case.
@Suite("A profile act that works clears the warning (#4391)", .serialized)
@MainActor
struct ProfileActWarningTests {
    enum Act: CaseIterable {
        case load, delete, rename, makeDefault, clearDefault
        case forget, restoreStarter, claim, switchLook
    }

    /// "Other" holds the connected screen and is live; "Target", a
    /// Starter where `starter`, holds a disconnected one.
    private func makeSeeded(starter: Bool) throws -> SettingsModel {
        let core = makeTestCore()
        core.onLog = { _ in }
        try core.guiConfigStore.save(GuiConfig())
        for display in core.state.workspaces.allDisplays {
            core.state.workspaces.removeDisplay(display.id)
        }
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: CGRect(x: 0, y: 0, width: 100, height: 100)
            )
        )
        for (name, screen) in [("Target", "B"), ("Other", "A")] {
            var profile = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: ["\(screen):100x100"])],
                spaces: ["1", "2"],
                spaceModes: ["1": .bsp, "2": .bsp],
                settings: TilingSettings()
            )
            profile.isStarterSetup = starter && name == "Target"
            try core.profiles.save(profile)
        }
        core.loadConfig()
        try #require(core.profiles.currentName == "Other")
        let model = makeTestModel(core: core)
        model.reload()
        try #require(!model.isDirty)
        return model
    }

    /// Runs `act` and answers whether it landed.
    private func run(_ act: Act, on model: SettingsModel) throws -> Bool {
        let core = model.core
        func defaults() -> Set<Int>? {
            model.profiles.summaries.first { $0.name == "Other" }?
                .defaultCounts
        }
        switch act {
        case .load:
            model.loadProfile(named: "Target")
            return model.activeProfile == "Target"
        case .delete:
            model.deleteProfile(named: "Target")
            return model.profiles.names == ["Other"]
        case .rename:
            model.renameProfile(from: "Target", to: "New")
            return model.profiles.names.contains("New")
        case .makeDefault:
            model.setDefaultProfile("Other", count: 1)
            return defaults() == [1]
        case .clearDefault:
            // A default to clear, set past the model.
            try core.setDefaultProfile("Other", count: 1)
            model.refreshProfiles()
            try #require(defaults() == [1])
            model.setDefaultProfile(nil, count: 1)
            return defaults() == []
        case .forget:
            let setup = try #require(
                model.profiles.knownSetups.first { !$0.isConnected }
            )
            model.forgetSetup(setup)
            return try core.profiles.read(name: "Target").monitorSets.isEmpty
        case .restoreStarter:
            model.restoreStarter(named: "Target")
            return core.profiles.currentName == "Target"
        case .claim:
            model.claimScreenSetup(["A:100x100"], for: "Target")
            return try core.profiles.read(name: "Other").monitorSets.isEmpty
        case .switchLook:
            let follows = model.lookFollows["Other"] == true
            return model.applyLookSwitch("Other", follows ? .own : .use)
        }
    }

    @Test("the act lands and the old sentence goes", arguments: Act.allCases)
    func workingActClears(act: Act) throws {
        let model = try makeSeeded(starter: act == .restoreStarter)
        model.profileWarning = "old"

        #expect(try run(act, on: model))

        #expect(model.profileWarning == nil)
    }

    /// Holds the clear before the act, never after its failure.
    @Test("an act that fails says so in the old sentence's place")
    func failingActWarns() throws {
        let model = try makeSeeded(starter: false)
        model.profileWarning = "old"

        model.loadProfile(named: "Gone")

        #expect(model.profileWarning != nil)
        #expect(model.profileWarning != "old")
    }
}
