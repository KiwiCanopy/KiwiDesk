import Foundation
import Testing

@testable import KiwiDeskCore

/// What the `layer.*` verbs leave in the files and the live gestures
/// (#4367): a delete's reach, a save that fails, a newer file.
@Suite("Layer commands and their files", .serialized)
@MainActor
struct LayerCommandFilesTests {
    private typealias Fixture = LayerCommandsTests

    /// Resize in both profiles, with live gestures of its own.
    private func core() throws -> (KiwiCore, LayerGestures) {
        let core = try Fixture.core()
        #expect(Fixture.run(core, "layer.add", "Resize", "star").isSuccess)
        let maps = Fixture.gestures(core)
        core.applyGestures(base: maps, profile: maps, scrollProfile: nil)
        return (core, maps)
    }

    /// Left in the shared base, a later add would bring the old one
    /// back.
    @Test("deleted from its last holder, a shared layer is gone")
    func deleteLast() throws {
        let (core, _) = try core()
        #expect(Fixture.run(core, "layer.delete", "Resize").isSuccess)
        KeepFixture.load("Home", core)
        #expect(Fixture.run(core, "layer.delete", "Resize").isSuccess)
        let shared = try #require(core.guiConfigStore.load()).layers
        #expect(!shared.contains { $0.name == "Resize" })
        let again = Fixture.run(core, "layer.add", "Resize", "moon")
        #expect(again.data?.objectValue?["rejoined"] == .bool(false))
        let work = try Fixture.layers(core, "Work")
        #expect(work.first { $0.name == "Resize" }?.icon == "moon")
    }

    @Test("live gestures leave with the layer, the shared ones with all")
    func deleteGestures() throws {
        let (core, _) = try core()
        #expect(Fixture.run(core, "layer.delete", "Resize").isSuccess)
        let live = core.mouse.gestures
        #expect(live.base.layers.contains("Resize"))
        #expect(live.profileOverride?.layers.contains("Resize") != true)
        #expect(
            Fixture.run(core, "layer.delete", "Resize", "every_profile")
                .isSuccess
        )
        #expect(!core.mouse.gestures.base.layers.contains("Resize"))
    }

    @Test("a save that fails puts the live gestures back")
    func failedSave() throws {
        let (core, maps) = try core()
        let folder = core.configDirectory
            .appendingPathComponent("profiles").path
        let files = FileManager.default
        func allow(_ mode: Int) throws {
            for path in [core.configDirectory.path, folder] {
                try files.setAttributes(
                    [.posixPermissions: mode],
                    ofItemAtPath: path
                )
            }
        }
        try allow(0o555)
        let failed = Fixture.run(core, "layer.rename", "Resize", "Size")
        try allow(0o755)
        #expect(!failed.isSuccess)
        #expect(core.mouse.gestures.base == maps)
        #expect(core.mouse.gestures.profileOverride == maps)
    }

    /// Neither decodes, so an edit would pass it by, the old name
    /// still in it.
    @Test("a file a newer KiwiDesk wrote refuses every edit")
    func newerFiles() throws {
        for shared in [true, false] {
            let (core, _) = try core()
            let file =
                shared
                ? core.guiConfigStore.url
                : try core.profiles.fileURL(name: "Home")
            var root = try #require(
                try JSONSerialization.jsonObject(
                    with: Data(contentsOf: file)
                ) as? [String: Any]
            )
            root["format"] = 9999
            try JSONSerialization.data(withJSONObject: root).write(to: file)
            for edit in Fixture.edits {
                let refused = core.execute(
                    edit[0],
                    args: edit.dropFirst().map(JSONValue.string)
                )
                #expect(
                    refused.error?.contains("newer KiwiDesk") == true,
                    "\(edit): \(refused.error ?? "")"
                )
            }
        }
    }
}
