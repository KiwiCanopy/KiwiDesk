import Foundation
import Testing

@testable import KiwiDeskCore

/// The `shortcut.*` verbs where one action has two keys (#4312): two
/// shared ones, or one shared and one a profile's own. Each verb acts
/// on the key it is given.
@Suite("Shortcut commands on a second key (#4312)", .serialized)
@MainActor
struct ShortcutSecondKeyCommandsTests {
    private static let lua = "KiwiDesk.focus(\"left\")"
    private static let j = KeyBinding(combo: "option+j", lua: lua)
    private static let l = KeyBinding(combo: "option+l", lua: lua)
    private static let h = KeyBinding(combo: "option+h", lua: lua)

    private func over(
        _ rows: [KeyBinding],
        removed: [String] = []
    ) -> KeyLayerOverride {
        KeyLayerOverride(
            layers: rows.isEmpty
                ? [] : [KeyLayer(name: KeyLayer.defaultName, bindings: rows)],
            removed: [KeyLayer.defaultName: removed]
        )
    }

    /// Work is loaded, Home stored; `shared` is gui.json's layer.
    private func core(
        _ shared: [KeyBinding],
        work: KeyLayerOverride? = nil,
        home: KeyLayerOverride? = nil
    ) throws -> KiwiCore {
        let core = try KeepFixture.core()
        var config = try #require(core.guiConfigStore.load())
        config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: shared)
        ]
        try core.guiConfigStore.save(config)
        var homeFile = KeepFixture.profile("Home")
        homeFile.layers = home
        try core.profiles.write(homeFile)
        var workFile = KeepFixture.profile("Work")
        workFile.layers = work
        try core.profiles.save(workFile)
        KeepFixture.load("Work", core)
        return core
    }

    private func base(_ core: KiwiCore) -> [KeyLayer] {
        core.guiConfigStore.load()?.layers ?? []
    }

    /// The chords `name` runs `lua` on, as its file resolves them; the
    /// shared ones for nil.
    private func chords(
        _ core: KiwiCore,
        _ name: String? = nil,
        _ lua: String = lua
    ) throws -> [String] {
        let shared = base(core)
        let own = try name.map { try core.profiles.read(name: $0).layers }
        let layers = own??.resolved(onto: shared) ?? shared
        return layers.flatMap(\.bindings).filter { $0.lua == lua }
            .map(\.combo)
    }

    private func remove(_ core: KiwiCore, _ chord: String) -> CommandResponse {
        core.execute("shortcut.remove", args: [.string(chord)])
    }

    private func set(
        _ core: KiwiCore,
        _ chord: String,
        _ direction: String
    ) -> CommandResponse {
        core.execute(
            "shortcut.set",
            args: [
                .string(chord), .string("focus"),
                .array([.string(direction)]),
            ]
        )
    }

    @Test(
        "one of two shared keys goes, the other stays",
        arguments: [("alt+j", "option+l"), ("alt+l", "option+j")]
    )
    func oneOfTwoShared(_ gone: String, _ kept: String) throws {
        let core = try core([Self.j, Self.l])
        #expect(remove(core, gone).isSuccess)
        #expect(try chords(core) == [kept])
        #expect(try chords(core, "Work") == [kept])
        #expect(try chords(core, "Home") == [kept])
    }

    @Test("a profile's own second key goes from that profile alone")
    func ownSecondKey() throws {
        let core = try core(
            [Self.j],
            work: over([Self.h]),
            home: over([Self.h])
        )
        #expect(remove(core, "alt+h").isSuccess)
        #expect(try chords(core) == ["option+j"])
        #expect(try chords(core, "Work") == ["option+j"])
        #expect(try chords(core, "Home") == ["option+j", "option+h"])
    }

    @Test("a shared key goes, the profiles' own ones stay")
    func sharedBesideOwn() throws {
        let core = try core(
            [Self.j],
            work: over([Self.h]),
            home: over([Self.h])
        )
        #expect(remove(core, "alt+j").isSuccess)
        #expect(try chords(core).isEmpty)
        #expect(try chords(core, "Work") == ["option+h"])
        #expect(try chords(core, "Home") == ["option+h"])
    }

    @Test("a profile that leaves the removed key out keeps no mark of it")
    func leftOutMarkGoes() throws {
        let core = try core(
            [Self.j, Self.l],
            home: over([], removed: ["option+l"])
        )
        #expect(remove(core, "alt+l").isSuccess)
        #expect(try core.profiles.read(name: "Home").layers == nil)
        #expect(try chords(core, "Home") == ["option+j"])
    }

    @Test("every key a list shows can be removed")
    func removesWhatTheListShows() throws {
        let core = try core([Self.j, Self.l], work: over([Self.h]))
        for chord in ["alt+l", "alt+h", "alt+j"] {
            #expect(remove(core, chord).isSuccess, "\(chord)")
        }
        #expect(try chords(core, "Work").isEmpty)
        #expect(!remove(core, "alt+j").isSuccess)
    }

    @Test("a set names the action another profile's second key runs")
    func takenByAnotherProfilesSecondKey() throws {
        let core = try core([Self.j], home: over([Self.h]))
        let reply = set(core, "alt+h", "right")
        #expect(reply.error?.contains(Self.lua) == true)
        #expect(try chords(core, nil, "KiwiDesk.focus(\"right\")").isEmpty)
    }

    @Test("a set names the action a second shared key runs")
    func takenByASecondSharedKey() throws {
        let core = try core([Self.j, Self.l])
        #expect(set(core, "alt+l", "right").error?.contains(Self.lua) == true)
        #expect(try chords(core) == ["option+j", "option+l"])
    }

    @Test("a set of a key the action already has here is answered ok")
    func alreadyBound() throws {
        let core = try core([Self.j, Self.l], work: over([Self.h]))
        for chord in ["alt+j", "alt+l", "alt+h"] {
            #expect(set(core, chord, "left").isSuccess, "\(chord)")
        }
        #expect(!set(core, "alt+k", "left").isSuccess)
    }

    @Test("a sequence's leader is refused on another profile's second key")
    func sequenceLeaderTaken() throws {
        let core = try core([Self.j], home: over([Self.h]))
        let reply = core.execute(
            "shortcut.set_sequence_key",
            args: [
                .string("alt+h"), .string("w"), .string("focus"),
                .array([.string("right")]),
            ]
        )
        #expect(reply.error?.contains(Self.lua) == true)
    }
}
