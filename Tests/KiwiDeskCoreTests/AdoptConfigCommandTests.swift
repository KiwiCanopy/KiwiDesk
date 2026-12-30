import Foundation
import Testing

@testable import KiwiDeskCore

/// `adopt_config`'s refusals (#4372), each leaving `init.lua` as it
/// was; `NavigationChordWriterTests` runs the adoption itself with
/// the GUI's sorting.
@Suite("adopt_config (#4372)", .serialized)
@MainActor
struct AdoptConfigCommandTests {
    private let handwritten = "KiwiDesk.set_gap_global(7)\n"

    /// A core whose `init.lua` is `source`, with a GUI's sorting.
    private func core(_ source: String) throws -> KiwiCore {
        let core = makeTestCore()
        core.onLog = { _ in }
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        try Data(source.utf8).write(to: core.configURL)
        core.loadConfig()
        core.settingsLink.classifyShortcuts = { _ in }
        return core
    }

    private func adopt(_ core: KiwiCore) -> CommandResponse {
        core.execute(KiwiCore.adoptConfigCommand)
    }

    private func file(_ core: KiwiCore) throws -> String {
        try String(contentsOf: core.configURL, encoding: .utf8)
    }

    @Test("It adopts once, and refuses what Settings manages")
    func adoptsOnce() throws {
        let core = try core(handwritten)
        var told = 0
        core.settingsLink.onConfigAdopted = { _ in told += 1 }
        #expect(!core.isGuiManaged)
        #expect(adopt(core).isSuccess)
        #expect(core.isGuiManaged && told == 1)
        #expect(try file(core).contains("-- KiwiDesk.set_gap_global(7)"))
        let adopted = try file(core)
        #expect(!adopt(core).isSuccess)
        #expect(try file(core) == adopted)
        #expect(told == 1)
        // Saving the edits would not lift it, so it is named first.
        core.settingsLink.isDraftDirty = { true }
        #expect(adopt(core).error?.contains("already manages") == true)
    }

    @Test("It refuses beside an unsaved draft")
    func draft() throws {
        let core = try core(handwritten)
        core.settingsLink.isDraftDirty = { true }
        #expect(adopt(core).error == KiwiCore.unsavedDraft)
        #expect(try file(core) == handwritten)
    }

    /// The gap ran, what follows the error did not.
    @Test("It refuses an init.lua that stopped at an error")
    func luaError() throws {
        let broken = handwritten + "error('stop')\n"
        let core = try core(broken)
        #expect(!core.isGuiManaged)
        #expect(adopt(core).error?.contains("init.lua has an error") == true)
        #expect(try file(core) == broken)
    }

    @Test("It refuses without the sorting Settings brings")
    func noSorting() throws {
        let core = try core(handwritten)
        core.settingsLink.classifyShortcuts = nil
        #expect(!adopt(core).isSuccess)
        #expect(try file(core) == handwritten)
    }

    /// The adoption stores what ran and comments out the file, so a
    /// line no load ran would be lost.
    @Test("It runs an init.lua edited since the last load first")
    func editedSinceTheLoad() throws {
        let core = try core(handwritten)
        try Data("KiwiDesk.set_gap_global(23)\n".utf8)
            .write(to: core.configURL)
        #expect(adopt(core).isSuccess)
        #expect(core.tiler.settings.gapsGlobal.outer.top == 23)
    }

    @Test("It judges the file on disk, not the one that ran")
    func brokenSinceTheLoad() throws {
        let broken = handwritten + "error('stop')\n"
        let core = try core(handwritten)
        try Data(broken.utf8).write(to: core.configURL)
        #expect(adopt(core).error?.contains("init.lua has an error") == true)
        #expect(try file(core) == broken)
    }

    @Test("Settings' own Adopt refuses the same file")
    func buttonRefusesABrokenFile() throws {
        let broken = handwritten + "error('stop')\n"
        let core = try core(handwritten)
        try Data(broken.utf8).write(to: core.configURL)
        #expect(throws: AdoptionRefusal.self) {
            try core.adoptConfigIntoGui { _ in }
        }
        #expect(try file(core) == broken)
        #expect(!core.isGuiManaged)
    }

    /// A load would write a starter file and seed `gui.json`.
    @Test("It refuses a file that is gone, and loads nothing")
    func missingFile() throws {
        let core = try core(handwritten)
        try FileManager.default.removeItem(at: core.configURL)
        #expect(adopt(core).error == "init.lua could not be read")
        #expect(!core.guiConfigStore.exists)
        #expect(core.tiler.settings.gapsGlobal.outer.top == 7)
    }
}
