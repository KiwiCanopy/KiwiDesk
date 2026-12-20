import AppKit
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Save whose profile write fails stores nothing, applies nothing
/// and keeps the draft (#4072). One whose profile landed, though
/// another kept the screens, is a Save.
@Suite("A Save that fails on disk keeps the draft (#4072)", .serialized)
@MainActor
struct FailedSaveKeepsDraftTests {
    private static let kept = SpaceID("1")
    private static let added = SpaceID("7")
    private static let rule = "com.example.x"

    private func makeSeeded(
        beside others: [String] = []
    ) throws -> (SettingsModel, KiwiCore) {
        let core = makeTestCore()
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
        for name in others + ["Desk"] {
            try core.profiles.save(
                Profile(
                    name: name,
                    monitorSets: [MonitorSet(monitors: ["A:100x100"])],
                    spaces: [Self.kept, "2"],
                    spaceModes: [Self.kept: .bsp, "2": .bsp],
                    settings: TilingSettings()
                )
            )
        }
        // Not `load_profile`, which claims the screens itself.
        core.loadConfig()
        #expect(core.profiles.currentName == "Desk")
        let model = makeTestModel(core: core)
        model.reload()
        #expect(!model.isDirty)
        return (model, core)
    }

    /// A settings, a Space and a rule edit; the new gap.
    private func edit(_ model: SettingsModel) -> CGFloat {
        let gap = model.config.settings.gapsGlobal.outer.top + 3
        model.config.settings.gapsGlobal.outer.top = gap
        model.config.spaces.append(Self.added)
        model.config.floatRules.append(Self.rule)
        #expect(model.isDirty)
        return gap
    }

    private func permit(_ core: KiwiCore, _ mode: Int) throws {
        try FileManager.default.setAttributes(
            [.posixPermissions: mode],
            ofItemAtPath: core.profiles.directory.path
        )
    }

    /// Whether `Other`'s file refuses a write.
    private func lock(_ core: KiwiCore, _ locked: Bool) throws {
        try FileManager.default.setAttributes(
            [.immutable: locked],
            ofItemAtPath: core.profiles.fileURL(name: "Other").path
        )
    }

    @Test("nothing is stored or applied, and the next Save lands it all")
    func failedWriteKeepsTheDraft() throws {
        let (model, core) = try makeSeeded()
        core.onLog = { _ in }
        core.state.workspaces.setMode(Self.kept, .monocle)
        let gap = edit(model)
        let before = core.tiler.settings
        let globals = try Data(contentsOf: core.guiConfigStore.url)
        try permit(core, 0o555)
        defer { try? permit(core, 0o755) }

        model.updateActiveProfile()

        #expect(model.profileWarning != nil)
        #expect(model.isDirty)
        #expect(model.config.floatRules.contains(Self.rule))
        #expect(model.config.settings.gapsGlobal.outer.top == gap)
        #expect(core.tiler.settings == before)
        #expect(core.state.workspaces[Self.added] == nil)
        #expect(core.state.workspaces[Self.kept]?.mode == .monocle)
        #expect(try Data(contentsOf: core.guiConfigStore.url) == globals)
        // A window return re-reads live: the draft outlasts it.
        model.followLive()
        #expect(model.isDirty)

        try permit(core, 0o755)
        model.updateActiveProfile()

        #expect(!model.isDirty)
        #expect(model.config.floatRules.contains(Self.rule))
        #expect(core.tiler.settings.gapsGlobal.outer.top == gap)
        #expect(core.state.workspaces[Self.added] != nil)
        #expect(core.state.workspaces[Self.kept]?.mode == .monocle)
        let stored = try core.profiles.read(name: "Desk")
        #expect(stored.settings.gapsGlobal.outer.top == gap)
        #expect(stored.spaces.contains(Self.added))
        #expect(stored.spaceModes[Self.kept] == .bsp)
    }

    /// `Other` still holds the connected screens and takes no write,
    /// so the claim behind the Save throws.
    @Test("a Save whose claim fails has landed")
    func failedClaimIsASave() throws {
        LocalizationManager.shared.select("en")
        let (model, core) = try makeSeeded(beside: ["Other"])
        core.onLog = { _ in }
        let gap = edit(model)
        try lock(core, true)
        defer { try? lock(core, false) }

        model.updateActiveProfile()

        // It says what landed and who kept the setup, never that the
        // Save failed (#4087).
        let warning = try #require(model.profileWarning)
        #expect(warning.contains("“Desk” was saved"))
        #expect(warning.contains("“Other”"))
        #expect(!warning.contains("failed"))
        #expect(!model.isDirty)
        #expect(model.config.floatRules.contains(Self.rule))
        #expect(core.tiler.settings.gapsGlobal.outer.top == gap)
        #expect(core.state.workspaces[Self.added] != nil)
        #expect(core.profiles.currentName == "Desk")
        let stored = try core.profiles.read(name: "Desk")
        #expect(stored.settings.gapsGlobal.outer.top == gap)
    }

    /// The Starter's file may have any name; a reader sees one.
    @Test("a Starter that keeps the setup reads by its shown name")
    func starterHolderReadsByItsName() throws {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var file = Profile(
            name: "kiwidesk-desk-1",
            monitorSets: [MonitorSet(monitors: ["A:100x100"])],
            spaces: ["1"],
            spaceModes: [:],
            settings: TilingSettings()
        )
        file.isStarterSetup = true
        try core.profiles.write(file)
        let sentence = ProfileClaimText.saved(
            ProfileClaimFailed(
                claimant: "Desk",
                holder: file.name,
                released: [],
                cause: CocoaError(.fileWriteNoPermission)
            ),
            in: core.profiles
        )
        #expect(sentence.contains("“\(ProfilesSection.starterName)”"))
        #expect(!sentence.contains(file.name))
    }

    /// The debt to an open draft hangs off the write, which landed.
    @Test("save_profile tells the draft though its claim fails")
    func failedClaimTellsTheDraft() throws {
        let (_, core) = try makeSeeded(beside: ["Other"])
        core.onLog = { _ in }
        var heard: [String] = []
        core.profiles.onCapturedLive = { name, _ in heard.append(name) }
        try lock(core, true)
        defer { try? lock(core, false) }

        let answer = core.execute("save_profile", args: [.string("Desk")])

        #expect(!answer.isSuccess)
        #expect(heard == ["Desk"])
    }
}
