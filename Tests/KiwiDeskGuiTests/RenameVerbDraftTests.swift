import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An open Settings draft beside the rename and move verbs, and a
/// Settings Save of a renamed Space (#4362).
@MainActor
@Suite("Renames and an open draft (#4362)", .serialized)
struct RenameVerbDraftTests {
    private let window = WindowID(41)

    /// Spaces a, b and c in "Desk", one window in b.
    private func seeded() throws -> (SettingsModel, KiwiCore) {
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        for id in ["a", "b", "c"] {
            core.state.workspaces.ensureSpace(SpaceID(id))
        }
        for space in core.state.workspaces.allSpaces
        where !["a", "b", "c"].contains(space.id.raw) {
            core.forwardWindows(of: space.id, to: "a")
        }
        core.state.windows.upsert(
            ManagedWindow(id: window, pid: 1, appName: "App")
        )
        core.state.workspaces.add(window, to: "b")
        try core.persistProfile(named: "Desk", modes: nil)
        try core.profiles.write(core.profiles.read(name: "Desk"))
        let model = makeTestModel(core: core)
        model.reload()
        core.settingsLink.isDraftDirty = { model.isDirty }
        core.onLiveProfileWritten = {
            model.adoptLiveWrite($0, persisted: $1)
        }
        try #require(model.config.spaces == ["a", "b", "c"])
        return (model, core)
    }

    @Test("a Settings Save of a renamed Space keeps its windows in it")
    func saveKeepsWindows() throws {
        let (model, core) = try seeded()
        core.state.workspaces.activate("b")
        #expect(model.renameSpace(from: "b", to: "mail"))
        model.updateActiveProfile()
        #expect(try core.profiles.read(name: "Desk").spaces.contains("mail"))
        #expect(core.state.workspaces["mail"]?.windows == [window])
        #expect(core.state.workspaces["b"] == nil)
        #expect(core.state.workspaces.activeSpace == "mail")
    }

    @Test("so does one that takes a deleted Space's name")
    func saveKeepsWindowsUnderAFreedName() throws {
        let (model, core) = try seeded()
        core.state.workspaces.activate("a")
        model.removeSpace("c")
        #expect(model.renameSpace(from: "b", to: "c"))
        model.updateActiveProfile()
        #expect(try core.profiles.read(name: "Desk").spaces == ["a", "c"])
        #expect(core.state.workspaces["c"]?.windows == [window])
        #expect(core.state.workspaces["b"] == nil)
    }

    @Test("a clean draft reads the new name")
    func cleanDraft() throws {
        let (model, core) = try seeded()
        let reply = core.execute(
            "rename_space",
            args: [.string("b"), .string("mail")]
        )
        #expect(reply.isSuccess)
        #expect(model.config.spaces == ["a", "mail", "c"])
        #expect(!model.isDirty)
    }

    @Test("a move lands in a dirty draft that renamed the Space")
    func moveIntoDraft() throws {
        let (model, core) = try seeded()
        #expect(model.renameSpace(from: "b", to: "mail"))
        let reply = core.execute(
            "move_space",
            args: [.string("b"), .number(1)]
        )
        #expect(reply == .ok())
        #expect(model.config.spaces == ["mail", "a", "c"])
        #expect(model.cleanConfig.spaces == ["b", "a", "c"])
        #expect(model.isDirty)
        #expect(
            try core.profiles.read(name: "Desk").spaces == ["b", "a", "c"]
        )
    }
}
