import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Save whose `gui.json` or `bindings.json` takes no write keeps
/// the global edits unsaved, though the profile beside them landed
/// (#4077).
@Suite("A failed globals write keeps the edits (#4077)", .serialized)
@MainActor
struct FailedGlobalsSaveKeepsEditsTests {
    private static let ignored = ["com.example.ignored"]

    private func makeModel() throws -> SettingsModel {
        let core = makeTestCore()
        core.onLog = { _ in }
        // One pinned screen: a bound profile loads only where its
        // screen count fits.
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
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        try core.guiConfigStore.save(config)
        try core.guiConfigStore.saveBindings([
            .number(1): DesktopBinding(profile: "Desk", desktop: 1)
        ])
        try core.profiles.save(
            Profile(
                name: "Desk",
                monitorSets: [MonitorSet(monitors: ["A:100x100"])],
                spaces: [SpaceID("1"), SpaceID("2")],
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        let model = makeTestModel(core: core)
        model.reload()
        #expect(!model.isDirty)
        return model
    }

    private func lock(_ url: URL, _ locked: Bool) throws {
        try FileManager.default.setAttributes(
            [.immutable: locked],
            ofItemAtPath: url.path
        )
    }

    @Test("gui.json refuses; the retry lands them")
    func sidecarRefuses() throws {
        let model = try makeModel()
        let core = model.core
        let url = core.guiConfigStore.url
        let gap = model.config.settings.gapsGlobal.outer.top + 3
        model.config.settings.gapsGlobal.outer.top = gap
        model.config.ignoreRules = Self.ignored
        model.config.scrollGesture.stepLength += 0.25
        let step = model.config.scrollGesture.stepLength
        try lock(url, true)
        defer { try? lock(url, false) }

        model.updateActiveProfile()

        #expect(model.profileWarning != nil)
        #expect(model.isDirty)
        #expect(model.config.ignoreRules == Self.ignored)
        #expect(model.config.scrollGesture.stepLength == step)
        // The profile landed, so its half is clean.
        let stored = try core.profiles.read(name: "Desk")
        #expect(stored.settings.gapsGlobal.outer.top == gap)
        #expect(model.cleanConfig.settings.gapsGlobal.outer.top == gap)

        try lock(url, false)
        model.updateActiveProfile()

        #expect(!model.isDirty)
        let saved = core.guiConfigStore.load()
        #expect(saved?.ignoreRules == Self.ignored)
        #expect(saved?.scrollGesture.stepLength == step)
    }

    /// The edits alone go back: a row dropped stays dropped, and the
    /// untouched one is the store's.
    @Test("bindings.json refuses; the binding edits stay")
    func bindingsRefuse() throws {
        let model = try makeModel()
        let url = model.core.guiConfigStore.bindingsFile.url
        model.config.profileBindings[.number(1)] = nil
        model.config.profileBindings[.number(2)] =
            DesktopBinding(profile: "Desk", desktop: 2)
        model.config.ignoreRules = Self.ignored
        try lock(url, true)
        defer { try? lock(url, false) }

        model.updateActiveProfile()

        #expect(model.isDirty)
        #expect(model.config.ignoreRules == Self.ignored)
        #expect(model.config.profileBindings[.number(1)] == nil)
        #expect(model.config.profileBindings[.number(2)] != nil)
        #expect(model.cleanConfig.profileBindings[.number(1)] != nil)
    }
}
