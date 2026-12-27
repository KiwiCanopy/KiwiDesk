import AppKit
import Foundation
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Save that is refused or fails says why on whichever page it is
/// pressed, and the sentence goes once a Save, a Revert or an Adopt
/// starts over (#4383). Main-actor spend: a model a case, and two
/// hosted headers a page.
@Suite("A failed Save says why, until it is dealt with (#4383)", .serialized)
@MainActor
struct SaveWarningTests {
    private static let foreign = "KiwiDesk.bind(\"cmd+1\", function() end)"

    /// Settings on the loaded profile "Desk", with an unsaved gap.
    private func makeDirty() throws -> SettingsModel {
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
        try core.profiles.save(
            Profile(
                name: "Desk",
                monitorSets: [MonitorSet(monitors: ["A:100x100"])],
                spaces: ["1", "2"],
                spaceModes: ["1": .bsp, "2": .bsp],
                settings: TilingSettings()
            )
        )
        core.loadConfig()
        try #require(core.profiles.currentName == "Desk")
        let model = makeTestModel(core: core)
        model.reload()
        try #require(model.profileWarning == nil)
        model.config.settings.gapsGlobal.outer.top += 3
        try #require(model.isDirty)
        return model
    }

    /// Settings on an init.lua only the Lua editor can show.
    private func makeLua() throws -> SettingsModel {
        let core = makeTestCore()
        core.onLog = { _ in }
        try core.guiConfigStore.save(GuiConfig())
        try Self.foreign.write(
            to: core.configURL,
            atomically: true,
            encoding: .utf8
        )
        let model = makeTestModel(core: core)
        model.reload()
        try #require(model.editingLua)
        return model
    }

    /// Runs `act` while `folder` takes no write.
    private func refusing(
        _ folder: URL,
        _ act: () throws -> Void
    ) throws {
        func permit(_ mode: Int) throws {
            try FileManager.default.setAttributes(
                [.posixPermissions: mode],
                ofItemAtPath: folder.path
            )
        }
        try permit(0o555)
        defer { try? permit(0o755) }
        try act()
    }

    /// Settings after a Save its profile folder refused.
    private func makeFailed() throws -> SettingsModel {
        let model = try makeDirty()
        try refusing(model.core.profiles.directory) {
            model.performPrimarySave()
        }
        try #require(model.profileWarning != nil)
        try #require(model.isDirty)
        return model
    }

    @Test(
        "every page draws the warning, inside the narrowest column",
        arguments: SettingsDestination.allCases,
        ["en", "de", "ru"]
    )
    func everyPageDrawsIt(page: SettingsDestination, locale: String) {
        LocalizationManager.shared.select(locale)
        defer { LocalizationManager.shared.select("en") }
        let width = SettingsShellWidth.narrowestColumn
        let model = makeTestModel(core: makeTestCore())
        model.show(.advanced, arrival: .still)
        model.navigate(to: page)
        func drawn(_ warning: String?) -> CGSize {
            model.profileWarning = warning
            return NSHostingController(
                rootView: SettingsHeaderBar(model: model, root: .advanced)
            )
            .sizeThatFits(in: CGSize(width: width, height: 600))
        }
        let quiet = drawn(nil)
        let warned = drawn(
            ProfileFailure.savingFailed(
                String(repeating: "The folder can't be written to. ", count: 4)
            )
        )
        #expect(warned.height > quiet.height)
        #expect(warned.width == width)
    }

    @Test("a Save that works takes the old warning away")
    func saveClears() throws {
        let model = try makeFailed()

        model.performPrimarySave()

        #expect(!model.isDirty)
        #expect(model.profileWarning == nil)
    }

    /// Holds the clear before the write, never after it.
    @Test("a Save that fails again says so again")
    func failingAgainWarns() throws {
        let model = try makeFailed()
        model.profileWarning = "old"

        try refusing(model.core.profiles.directory) {
            model.performPrimarySave()
        }

        #expect(model.profileWarning != nil)
        #expect(model.profileWarning != "old")
    }

    @Test("a Save as New Profile that works takes it away")
    func namingSaveClears() throws {
        let model = try makeFailed()

        model.saveAsNewProfile(named: "Second")

        #expect(model.core.profiles.currentName == "Second")
        #expect(model.profileWarning == nil)
    }

    @Test("a saved copy takes it away")
    func copyClears() throws {
        let model = try makeFailed()
        model.target = .storedProfile("Desk")

        model.saveEditedProfileCopy(named: "Copy")

        #expect(model.target == .storedProfile("Copy"))
        #expect(model.profileWarning == nil)
    }

    @Test("Revert takes it away")
    func revertClears() throws {
        let model = try makeFailed()

        model.revertAll()

        #expect(!model.isDirty)
        #expect(model.profileWarning == nil)
    }

    /// Discard, on closing the window or leaving, is a Revert too.
    @Test("a discarded draft takes it away")
    func discardClears() throws {
        let model = try makeFailed()

        model.revert()

        #expect(model.profileWarning == nil)
    }

    /// Load, a new edit target and the other "Discard & …" doors.
    @Test("a confirmed discard dialog takes it away")
    func discardDialogClears() throws {
        let model = try makeFailed()
        model.discardingEdits(message: "", confirmLabel: "") {
            model.reload()
        }

        model.confirmPendingDiscard(try #require(model.pendingDiscard))

        #expect(!model.isDirty)
        #expect(model.profileWarning == nil)
    }

    @Test("a Lua Save that can't be written says so, then goes")
    func luaSaveWarns() throws {
        let model = try makeLua()
        let mine = Self.foreign + "\n-- mine"
        model.luaSource = mine

        try refusing(model.core.configDirectory) {
            model.performPrimarySave()
        }

        #expect(model.profileWarning != nil)
        #expect(model.luaSource == mine)
        #expect(model.isDirty)

        model.performPrimarySave()

        #expect(!model.isDirty)
        #expect(model.profileWarning == nil)
    }

    @Test("an Adopt that can't be written says so, then goes")
    func adoptWarns() throws {
        let model = try makeLua()

        try refusing(model.core.configDirectory) { model.adoptIntoGui() }

        #expect(model.profileWarning != nil)
        #expect(model.editingLua)

        model.adoptIntoGui()

        #expect(!model.editingLua)
        #expect(model.profileWarning == nil)
    }
}
