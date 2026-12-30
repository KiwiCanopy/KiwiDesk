import Foundation
import Testing

@testable import KiwiDeskCore

/// What `shortcut.restore_defaults` does to the profiles that are not
/// live (#4363): the reply stands in for the question Settings asks.
@Suite("Restore Defaults in other profiles", .serialized)
@MainActor
struct RestoreDefaultsElsewhereTests {
    private func restore(_ core: KiwiCore) -> CommandResponse {
        core.execute(
            "shortcut.restore_defaults",
            args: [.string("every_profile")]
        )
    }

    /// Home has `row` in place of the first seeded shortcut.
    private func desk(
        _ row: (KeyBinding) -> KeyBinding
    ) throws -> (core: KiwiCore, first: KeyBinding) {
        let core = try LayerCommandsTests.core()
        #expect(restore(core).isSuccess)
        let first = try #require(
            try LayerCommandsTests.layers(core, "Home").first {
                $0.isDefault
            }?.bindings.first
        )
        var home = try core.profiles.read(name: "Home")
        home.layers = KeyLayerOverride(
            layers: [
                KeyLayer(name: KeyLayer.defaultName, bindings: [row(first)])
            ],
            removed: [KeyLayer.defaultName: [first.combo]]
        )
        try core.profiles.write(home)
        return (core, first)
    }

    private func entries(_ answer: CommandResponse, _ key: String)
        -> [[String: JSONValue]]
    {
        (answer.data?.objectValue?[key]?.arrayValue ?? [])
            .compactMap(\.objectValue)
    }

    @Test("a shortcut another profile loses is named with its profile")
    func lossIsNamed() throws {
        let (core, _) = try desk { KeyBinding(combo: $0.combo, lua: "own()") }
        let answer = restore(core)
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        let lost = entries(answer, "removed_elsewhere")
        #expect(lost.map { $0["lua"] } == [.string("own()")])
        #expect(lost.map { $0["profile"] } == [.string("Home")])
        #expect(entries(answer, "not_restored").isEmpty)
    }

    @Test("a default a key sequence keeps out is named, the sequence kept")
    func refusedSeedIsNamed() throws {
        let (core, first) = try desk {
            KeyBinding.sequence(
                combo: $0.combo,
                label: "Go",
                steps: [KeyBinding(combo: "f", lua: "f()")]
            )
        }
        let answer = restore(core)
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        let refused = entries(answer, "not_restored")
        #expect(refused.map { $0["lua"] } == [.string(first.lua)])
        #expect(refused.map { $0["profile"] } == [.string("Home")])
        #expect(entries(answer, "removed_elsewhere").isEmpty)
        let home = try LayerCommandsTests.layers(core, "Home")
        #expect(home.flatMap(\.bindings).contains(where: \.isSequence))
    }

    /// A resize row carries the number, so an unkept one would stay in
    /// the shortcuts after its own revert.
    @Test("a resize step nobody kept is not written into the shortcuts")
    func unkeptStep() throws {
        let core = try LayerCommandsTests.core()
        #expect(restore(core).isSuccess)
        let before = try LayerCommandsTests.layers(core, "Work")
        core.tiler.settings.resizeStep += 30
        #expect(restore(core).isSuccess)
        let after = try LayerCommandsTests.layers(core, "Work")
        #expect(
            after.flatMap(\.bindings).map(\.lua)
                == before.flatMap(\.bindings).map(\.lua)
        )
        // Vacuity: a resize row is among them.
        #expect(
            after.flatMap(\.bindings).contains { $0.lua.contains("resize") }
        )
    }

    @Test("a file a newer KiwiDesk wrote refuses every_profile")
    func newerFiles() throws {
        for core in try KeepFixture.newerFiles(LayerCommandsTests.core) {
            #expect(
                restore(core).error?.contains("newer KiwiDesk") == true
            )
        }
    }
}
