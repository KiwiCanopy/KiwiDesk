import Foundation
import Testing

@testable import KiwiDeskCore

/// `set_reach … shared` for a shortcut (#4369): it takes the chord from
/// the shared row on it, for profiles the call does not name.
@Suite("set_reach, a shortcut for every profile", .serialized)
@MainActor
struct ReachSharedShortcutTests {
    private typealias Layers = LayerCommandsTests
    private let chord = "control+option+y"

    /// The files share `row`; Work has a shortcut of its own on its
    /// chord, and Home follows.
    private func desk(_ row: KeyBinding) throws -> KiwiCore {
        let core = try Layers.core()
        var config = try #require(core.guiConfigStore.load())
        config.layers = [KeyLayer(name: KeyLayer.defaultName, bindings: [row])]
        try core.saveGuiConfig(config, keepingLiveModesExcept: [])
        var work = try core.profiles.read(name: "Work")
        work.layers = KeyLayerOverride(
            layers: [
                KeyLayer(
                    name: KeyLayer.defaultName,
                    bindings: [KeyBinding(combo: chord, lua: "own()")]
                )
            ]
        )
        try core.profiles.write(work)
        return core
    }

    private func share(_ core: KiwiCore) -> CommandResponse {
        core.execute(
            "set_reach",
            args: [
                .string("/shortcuts/default/" + chord), .string("shared"),
            ]
        )
    }

    @Test("a shared key sequence on the chord refuses, and stays")
    func sharedSequence() throws {
        let core = try desk(
            KeyBinding.sequence(
                combo: chord,
                label: "Go",
                steps: [KeyBinding(combo: "f", lua: "f()")]
            )
        )
        let answer = share(core)
        #expect(
            answer.error?.contains("key sequence") == true,
            "\(answer.error ?? "succeeded")"
        )
        let home = try Layers.layers(core, "Home")
        #expect(home.flatMap(\.bindings).contains(where: \.isSequence))
    }

    @Test("a shared shortcut it replaces is named with its profile")
    func sharedRow() throws {
        let core = try desk(KeyBinding(combo: chord, lua: "old()"))
        let answer = share(core)
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        let lost =
            (answer.data?.objectValue?["removed_elsewhere"]?.arrayValue
            ?? []).compactMap(\.objectValue)
        #expect(lost.map { $0["lua"] } == [.string("old()")])
        #expect(lost.map { $0["profile"] } == [.string("Home")])
    }

    @Test("with a profile named shared, the word is refused")
    func profileNamedShared() throws {
        let core = try desk(KeyBinding(combo: chord, lua: "old()"))
        try core.profiles.write(KeepFixture.profile("shared"))
        #expect(share(core).error?.contains("named shared") == true)
        let home = try Layers.layers(core, "Home").flatMap(\.bindings)
        #expect(home.contains { $0.lua == "old()" })
    }

    @Test("a file a newer KiwiDesk wrote refuses")
    func newerFiles() throws {
        let row = KeyBinding(combo: chord, lua: "old()")
        for core in try KeepFixture.newerFiles({ try desk(row) }) {
            #expect(share(core).error?.contains("newer KiwiDesk") == true)
        }
    }
}
