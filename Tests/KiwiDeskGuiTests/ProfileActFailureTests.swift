import AppKit
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A profile Load or Delete that fails says so on every surface, and
/// Settings keeps the draft where nothing was loaded or deleted
/// (#4089).
@Suite("A failed profile Load or Delete says so (#4089)", .serialized)
@MainActor
struct ProfileActFailureTests {
    /// "Other" holds the connected screen and is live.
    private func makeSeeded() throws -> KiwiCore {
        LocalizationManager.shared.select("en")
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
            try core.profiles.save(
                Profile(
                    name: name,
                    monitorSets: [
                        MonitorSet(monitors: ["\(screen):100x100"])
                    ],
                    spaces: ["1", "2"],
                    spaceModes: ["1": .bsp, "2": .bsp],
                    settings: TilingSettings()
                )
            )
        }
        core.loadConfig()
        try #require(core.profiles.currentName == "Other")
        return core
    }

    private func lock(_ core: KiwiCore, _ locked: Bool) throws {
        try FileManager.default.setAttributes(
            [.immutable: locked],
            ofItemAtPath: core.profiles.fileURL(name: "Other").path
        )
    }

    private func breakTarget(_ core: KiwiCore) throws {
        try Data("{".utf8).write(
            to: core.profiles.fileURL(name: "Target")
        )
    }

    /// Settings with an unsaved gap edit.
    private func makeDirty(_ core: KiwiCore) throws -> SettingsModel {
        let model = makeTestModel(core: core)
        model.reload()
        try #require(model.profileWarning == nil)
        model.config.settings.gapsGlobal.outer.top += 3
        try #require(model.isDirty)
        return model
    }

    @Test("CONTROL a Load that works warns of nothing")
    func loadWorks() throws {
        let core = try makeSeeded()
        let model = try makeDirty(core)
        model.loadProfile(named: "Target")
        #expect(model.activeProfile == "Target")
        #expect(!model.isDirty)
        #expect(model.profileWarning == nil)
    }

    @Test("Settings shows a Load that landed, and who kept the setup")
    func settingsClaimFails() throws {
        let core = try makeSeeded()
        let model = try makeDirty(core)
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        try lock(core, true)
        defer { try? lock(core, false) }
        model.loadProfile(named: "Target")
        let warning = try #require(model.profileWarning)
        #expect(warning.contains("“Target” was loaded"))
        #expect(warning.contains("“Other”"))
        #expect(!warning.contains("failed"))
        #expect(model.activeProfile == "Target")
        #expect(!model.isDirty)
        #expect(logs.contains { $0.hasPrefix("profile load failed") })
    }

    /// The pick moved the live pins, so a draft left on the old ones
    /// would write them back.
    @Test("a setup pick whose claim fails still moves the draft's pins")
    func pickClaimFailsAdoptsPins() throws {
        let core = try makeSeeded()
        let slot = try #require(ScreenSlotKey(count: 1, number: 1))
        var target = try core.profiles.read(name: "Target")
        target.pin("2", to: slot)
        try core.profiles.write(target)
        core.apply(profile: target, cause: .event)
        core.spacePins = [:]
        let model = makeTestModel(core: core)
        model.reload()
        try #require(model.config.spacePins["2"] == nil)
        try lock(core, true)
        defer { try? lock(core, false) }

        model.claimScreenSetup(["A:100x100"], for: "Target")

        let warning = try #require(model.profileWarning)
        #expect(warning.contains("“Target” now has this screen setup"))
        #expect(warning.contains("“Other”"))
        #expect(!warning.contains("failed"))
        #expect(model.config.spacePins["2"] == slot)
        #expect(!model.isDirty)
    }

    @Test("a setup pick that did not land still says it failed")
    func pickFails() throws {
        let core = try makeSeeded()
        let model = makeTestModel(core: core)
        model.reload()
        try breakTarget(core)
        model.claimScreenSetup(["A:100x100"], for: "Target")
        let warning = try #require(model.profileWarning)
        #expect(warning.hasPrefix("Saving failed: "))
    }

    @Test("a Starter restore that landed never reads as failed")
    func starterRestoreClaimFails() throws {
        let core = try makeSeeded()
        var starter = try core.profiles.read(name: "Target")
        starter.isStarterSetup = true
        try core.profiles.write(starter)
        let model = makeTestModel(core: core)
        model.reload()
        try lock(core, true)
        defer { try? lock(core, false) }

        model.restoreStarter(named: "Target")

        let warning = try #require(model.profileWarning)
        #expect(warning.contains("was loaded"))
        #expect(warning.contains("“Other”"))
        #expect(!warning.contains("failed"))
        #expect(core.profiles.currentName == "Target")
    }

    @Test("Settings keeps the draft over an unreadable profile")
    func settingsUnreadable() throws {
        let core = try makeSeeded()
        let model = try makeDirty(core)
        try breakTarget(core)
        model.loadProfile(named: "Target")
        let warning = try #require(model.profileWarning)
        #expect(warning.hasPrefix("Loading failed: "))
        #expect(model.activeProfile == "Other")
        #expect(model.isDirty)
        #expect(model.profiles.broken.map(\.name) == ["Target"])
    }

    @Test("Settings keeps the draft over a refused Delete")
    func settingsDelete() throws {
        let core = try makeSeeded()
        let model = try makeDirty(core)
        try lock(core, true)
        defer { try? lock(core, false) }
        model.deleteProfile(named: "Other")
        let warning = try #require(model.profileWarning)
        #expect(warning.hasPrefix("Deleting failed: "))
        #expect(model.profiles.names.contains("Other"))
        #expect(model.isDirty)
    }

    // MARK: - The alerts

    /// What KiwiHub's pick of "Target" presents.
    private func pick(_ core: KiwiCore) throws -> [ProfileFailure] {
        let controller = JumpPanelController(core: core)
        var shown: [ProfileFailure] = []
        controller.presentFailure = { shown.append($0) }
        controller.loadProfile("Target")
        return shown
    }

    @Test("KiwiHub's pick alerts, titled by what failed")
    func kiwiHub() throws {
        let core = try makeSeeded()
        try lock(core, true)
        let kept = try pick(core)
        try lock(core, false)
        #expect(kept.map(\.title) == ["Couldn't Update the Other Profile"])
        #expect(kept.first?.message.contains("was loaded") == true)
        #expect(core.profiles.currentName == "Target")
        #expect(try pick(core).isEmpty)

        try breakTarget(core)
        let failed = try pick(core)
        #expect(failed.map(\.title) == ["Couldn't Load Profile"])
        #expect(failed.first?.message.hasPrefix("Loading failed") == true)
    }

    /// The alert is modal, so the panel leaves before it shows (#4119).
    @Test("KiwiHub's Save as New that landed closes, naming the holder")
    func kiwiHubSaveAsNew() throws {
        let core = try makeSeeded()
        let controller = JumpPanelController(core: core)
        var shown: [ProfileFailure] = []
        var closedFirst = false
        controller.presentFailure = { [unowned controller] in
            closedFirst = controller.presence.leaving
            shown.append($0)
        }
        try lock(core, true)
        let landed = controller.saveNewProfile("Fresh")
        try lock(core, false)
        #expect(landed && closedFirst)
        #expect(core.profiles.currentName == "Fresh")
        #expect(shown.map(\.title) == ["Couldn't Update the Other Profile"])
        let message = try #require(shown.first?.message)
        #expect(message.contains("“Fresh” was saved"))
        #expect(message.contains("“Other”"))
        #expect(!message.contains("failed"))

        // CONTROL: one that works closes and alerts nothing.
        let second = JumpPanelController(core: core)
        second.presentFailure = { shown.append($0) }
        #expect(second.saveNewProfile("Second"))
        #expect(second.presence.leaving)
        #expect(shown.count == 1)
    }

    @Test("KiwiHub's Save as New that did not land says so, no alert")
    func kiwiHubSaveRefused() throws {
        let core = try makeSeeded()
        var starter = try core.profiles.read(name: "Target")
        starter.isStarterSetup = true
        try core.profiles.write(starter)
        let controller = JumpPanelController(core: core)
        var shown: [ProfileFailure] = []
        controller.presentFailure = { shown.append($0) }
        #expect(!controller.saveNewProfile("Target"))
        #expect(!controller.presence.leaving, "the field stays open")
        #expect(shown.isEmpty)
        #expect(core.profiles.currentName == "Other")
    }

    @Test("Keep's failure names the layout")
    func keepLayout() {
        LocalizationManager.shared.select("en")
        let failure = ProfileFailure.keepLayout(
            ProfileSaveError.screenCountMismatch(expected: [1], live: 2)
        )
        #expect(failure.title == "Couldn't Save Layout")
        #expect(failure.message.hasPrefix("Saving failed: "))
    }

    @Test("Config Issues' Delete alerts")
    func configIssues() throws {
        let core = try makeSeeded()
        let model = ConfigIssuesModel()
        var shown: [ProfileFailure] = []
        model.presentFailure = { shown.append($0) }
        try lock(core, true)
        model.deleteProfile("Other", in: core)
        try lock(core, false)
        #expect(shown.map(\.title) == ["Couldn't Delete Profile"])
        #expect(shown.first?.message.hasPrefix("Deleting failed") == true)
        model.deleteProfile("Other", in: core)
        #expect(shown.count == 1)
        #expect(!core.profiles.list().contains("Other"))
    }
}
