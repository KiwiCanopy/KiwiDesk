import Foundation
import Testing

@testable import KiwiDeskCore

/// `kiwivision.rename_lens` (#4362): the stored name, its shortcuts
/// and its marks move at once, and nothing else is stored.
@Suite("Renaming a lens by verb (#4362)", .serialized)
@MainActor
struct RenameLensCommandTests {
    private func managed() throws -> KiwiCore {
        let core = try KeepFixture.core()
        var config = GuiConfig()
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "control+option+w",
                        lua: LensLuaArg.toggle("Writing"),
                        label: LensLuaArg.label("Writing")
                    )
                ]
            )
        ]
        try core.guiConfigStore.save(config)
        KeepFixture.load("Work", core)
        core.setAppWide(persisting: true) {
            $0.visionLenses = [
                VisionLens(name: "Writing"), VisionLens(name: "Mail"),
            ]
        }
        try #require(core.kiwiVisionStoredLenses.count == 2)
        return core
    }

    private func rename(
        _ core: KiwiCore,
        _ old: String,
        _ new: String
    ) -> CommandResponse {
        core.execute(
            "kiwivision.rename_lens",
            args: [.string(old), .string(new)]
        )
    }

    @Test("the lens, its shortcut and its label take the name")
    func follows() throws {
        let core = try managed()
        let reply = rename(core, "writing", "Draft")
        #expect(
            reply == .ok(.object(["rule_profiles": .array([.string("Work")])]))
        )
        #expect(core.kiwiVisionStoredLenses.map(\.name) == ["Draft", "Mail"])
        #expect(core.appWide.visionLenses.map(\.name) == ["Draft", "Mail"])
        let row = core.guiConfigStore.load()?.layers.first?.bindings.first
        #expect(row?.lua == LensLuaArg.toggle("Draft"))
        #expect(row?.label == LensLuaArg.label("Draft"))
        #expect(row?.combo == "control+option+w")
    }

    @Test("the profiles' marks take the name")
    func marksFollow() throws {
        let core = try managed()
        var work = try core.profiles.read(name: "Work")
        work.lensReach = [VisionLens.reachKey("Writing"): false]
        try core.profiles.write(work)
        #expect(rename(core, "Writing", "Draft").isSuccess)
        let marks = try core.profiles.read(name: "Work").lensReach
        #expect(marks == [VisionLens.reachKey("Draft"): false])
    }

    @Test("another session edit of the lens stays unsaved")
    func storesTheNameAlone() throws {
        let core = try managed()
        core.setAppWide(persisting: false) {
            $0.visionLenses[0].apps = ["test.kiwi.notes"]
        }
        #expect(rename(core, "Writing", "Draft").isSuccess)
        #expect(core.kiwiVisionStoredLenses.first?.apps == [])
        #expect(core.appWide.visionLenses.first?.apps == ["test.kiwi.notes"])
    }

    @Test("a refused rename changes nothing")
    func refusals() throws {
        let core = try managed()
        core.setAppWide(persisting: false) {
            $0.visionLenses.append(VisionLens(name: "Scratch"))
        }
        let long = String(repeating: "a", count: 41)
        for (old, new) in [
            ("Writing", "MAIL"), ("Writing", "scratch"), ("Writing", " "),
            ("Writing", long), ("Scratch", "Draft"), ("Nope", "Draft"),
        ] {
            #expect(!rename(core, old, new).isSuccess, "\(old) to \(new)")
        }
        core.settingsLink.isDraftDirty = { true }
        #expect(
            rename(core, "Writing", "Draft") == .fail(KiwiCore.unsavedDraft)
        )
        #expect(
            core.kiwiVisionStoredLenses.map(\.name) == ["Writing", "Mail"]
        )
    }

    @Test("a lens name gui.json did not take is no success")
    func unwrittenNameFails() throws {
        let core = try managed()
        // Told between the shortcuts' write and the lens's own.
        core.onRulesKept = { [url = core.guiConfigStore.url] in
            try? Data("{".utf8).write(to: url)
        }
        #expect(!rename(core, "Writing", "Draft").isSuccess)
    }

    /// "Zoo" does not decode, so no table holds the mark it stores.
    @Test("a profile a newer KiwiDesk wrote refuses before any write")
    func newerProfileRefuses() throws {
        let core = try managed()
        var work = try core.profiles.read(name: "Work")
        work.lensReach = ["Writing": true]
        try core.profiles.write(work)
        var zoo = KeepFixture.profile("Zoo")
        zoo.lensReach = ["Writing": true]
        try core.profiles.write(zoo)
        let file = try core.profiles.fileURL(name: "Zoo")
        var root = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: file))
                as? [String: Any]
        )
        root["format"] = 9999
        try JSONSerialization.data(withJSONObject: root).write(to: file)
        let files = [
            core.guiConfigStore.url, try core.profiles.fileURL(name: "Work"),
        ]
        let before = try files.map { try Data(contentsOf: $0) }
        let error = rename(core, "Writing", "Draft").error
        #expect(error?.contains("written by a newer KiwiDesk") == true)
        #expect(try files.map { try Data(contentsOf: $0) } == before)
        #expect(
            core.kiwiVisionStoredLenses.map(\.name) == ["Writing", "Mail"]
        )
    }

    @Test("a new spelling of its own name is no clash")
    func respelled() throws {
        let core = try managed()
        #expect(rename(core, "Writing", "WRITING").isSuccess)
        #expect(
            core.kiwiVisionStoredLenses.map(\.name) == ["WRITING", "Mail"]
        )
    }
}
