import Foundation
import Testing

@testable import KiwiDeskCore

/// `set_shortcut_base` (#4363): the "Shortcuts use" switch and its
/// Save, for every profile at once.
@Suite("set_shortcut_base", .serialized)
@MainActor
struct ShortcutBaseCommandTests {
    private let floating = "KiwiDesk.toggle_floating()"
    private let sticky = "KiwiDesk.toggle_sticky()"
    private let taker = "KiwiDesk.reload_config()"
    private let drag = GestureKey(.tap5, [.control, .option])
    private let dragOnHyper = GestureKey(.tap5, [.hyper])

    /// The files share `f`, `s` and `t` on ⌃⌥, `t`'s Hyper chord being
    /// another row's, and one gesture. Home leaves `s` out and has a
    /// row and a gesture of its own.
    private func desk() throws -> KiwiCore {
        let core = try LayerCommandsTests.core()
        var config = try #require(core.guiConfigStore.load())
        func row(_ key: String, _ lua: String) -> KeyBinding {
            KeyBinding(combo: "control+option+" + key, lua: lua)
        }
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    row("f", floating), row("s", sticky), row("t", "t()"),
                    KeyBinding(combo: "hyper+t", lua: taker),
                ]
            )
        ]
        config.gesture = LayerGestures(
            defaultLayer: GestureMap([
                drag: .bound(.run(LuaAction(lua: "g()")))
            ])
        )
        try core.saveGuiConfig(config, keepingLiveModesExcept: [])
        var home = try core.profiles.read(name: "Home")
        home.layers = KeyLayerOverride(
            layers: [
                KeyLayer(
                    name: KeyLayer.defaultName,
                    bindings: [row("y", "own()")]
                )
            ],
            removed: [KeyLayer.defaultName: ["control+option+s"]]
        )
        home.gesture = LayerGestures(
            defaultLayer: GestureMap(
                [
                    GestureKey(.tap4, [.control, .option]): .bound(
                        .run(LuaAction(lua: "own()"))
                    )
                ]
            )
        )
        try core.profiles.write(home)
        return core
    }

    private func move(_ core: KiwiCore, _ base: String) -> CommandResponse {
        core.execute("set_shortcut_base", args: [.string(base)])
    }

    private func chords(_ core: KiwiCore, _ profile: String) throws
        -> [String: String]
    {
        let rows = try LayerCommandsTests.layers(core, profile)
            .flatMap(\.bindings)
        return Dictionary(rows.map { ($0.lua, $0.combo) }) { $1 }
    }

    @Test("shared rows move for every profile, a left-out one stays out")
    func movesEveryProfile() throws {
        let core = try desk()
        let answer = move(core, "hyper")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        let work = try chords(core, "Work")
        #expect(work[floating] == "hyper+f")
        #expect(work[sticky] == "hyper+s")
        let home = try chords(core, "Home")
        #expect(home[floating] == "hyper+f")
        #expect(home[sticky] == nil)
        #expect(home["own()"] == "control+option+y")
        let file = try #require(core.guiConfigStore.load())
        #expect(file.shortcutBase == .hyper)
        #expect(answer.data?.objectValue?["moved"] == .number(2))
    }

    @Test("the reply says what stayed, and why")
    func namesWhatStayed() throws {
        let core = try desk()
        let data = try #require(move(core, "hyper").data?.objectValue)
        let left = (data["left"]?.arrayValue ?? []).compactMap(\.objectValue)
        #expect(
            left.compactMap { $0["lua"]?.stringValue } == ["t()", "own()"]
        )
        #expect(
            left.compactMap { $0["reason"]?.stringValue }
                == ["taken", "profile", "profile"]
        )
        #expect(left.last?["gesture"] == .string("tap4"))
        #expect(left.last?["profile"] == .string("Home"))
        #expect(try chords(core, "Work")["t()"] == "control+option+t")
    }

    /// Home still has a row and a gesture on them (#4579).
    @Test("nothing moves onto a chord the live profile leaves out")
    func leftOutChordHolds() throws {
        let core = try desk()
        var config = try #require(core.guiConfigStore.load())
        config.gesture[KeyLayer.defaultName][dragOnHyper] = .bound(
            .run(LuaAction(lua: "h()"))
        )
        try core.saveGuiConfig(config, keepingLiveModesExcept: [])
        var work = try core.profiles.read(name: "Work")
        work.layers = KeyLayerOverride(
            layers: [],
            removed: [KeyLayer.defaultName: ["hyper+t"]]
        )
        work.gesture = LayerGestures(
            defaultLayer: GestureMap([dragOnHyper: .unbound])
        )
        try core.profiles.write(work)
        KeepFixture.load("Work", core)
        let answer = move(core, "hyper")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(try chords(core, "Work")["t()"] == "control+option+t")
        let home = try chords(core, "Home")
        #expect(home[taker] == "hyper+t")
        #expect(home["t()"] == "control+option+t")
        let file = try #require(core.guiConfigStore.load())
        let shared = file.gesture[KeyLayer.defaultName]
        #expect(shared[drag]?.action != nil)
        #expect(shared[dragOnHyper]?.action != nil)
        let left = answer.data?.objectValue?["left"]?.arrayValue ?? []
        let taken = left.compactMap(\.objectValue).filter {
            $0["reason"] == .string("taken")
        }
        #expect(taken.count == 2)
    }

    /// Work leaves the shared gesture out, and its Hyper key is taken.
    @Test("a shared gesture the live profile hides is listed too")
    func hiddenGestureLeft() throws {
        let core = try desk()
        var config = try #require(core.guiConfigStore.load())
        config.gesture[KeyLayer.defaultName][dragOnHyper] = .bound(
            .run(LuaAction(lua: "h()"))
        )
        try core.saveGuiConfig(config, keepingLiveModesExcept: [])
        var work = try core.profiles.read(name: "Work")
        work.gesture = LayerGestures(
            defaultLayer: GestureMap([drag: .unbound])
        )
        try core.profiles.write(work)
        KeepFixture.load("Work", core)
        let answer = move(core, "hyper")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        let left = answer.data?.objectValue?["left"]?.arrayValue ?? []
        #expect(
            left.compactMap(\.objectValue).contains {
                $0["gesture"] == .string("tap5")
                    && $0["reason"] == .string("taken")
            }
        )
    }

    @Test("a file a newer KiwiDesk wrote refuses")
    func newerFiles() throws {
        for core in try KeepFixture.newerFiles(desk) {
            #expect(
                move(core, "hyper").error?.contains("newer KiwiDesk") == true
            )
            #expect(core.mouse.gestures.shortcutBase == .standard)
        }
    }

    @Test("gestures move in the files and at once, and back again")
    func gesturesMove() throws {
        let core = try desk()
        let before = try #require(core.guiConfigStore.load())
        #expect(move(core, "hyper").isSuccess)
        let live = core.mouse.gestures
        #expect(live.shortcutBase == .hyper)
        #expect(live.resolved[dragOnHyper] == .run(LuaAction(lua: "g()")))
        #expect(live.resolved[drag] == nil)
        let file = try #require(core.guiConfigStore.load())
        #expect(
            file.gesture[KeyLayer.defaultName][dragOnHyper]?.action
                == .run(LuaAction(lua: "g()"))
        )
        #expect(move(core, "control+option").isSuccess)
        let after = try #require(core.guiConfigStore.load())
        #expect(after.shortcutBase == before.shortcutBase)
        #expect(after.gesture == before.gesture)
        #expect(live.resolved[drag] == .run(LuaAction(lua: "g()")))
    }

    /// Left on its old key, it would be saved as a new shared one.
    @Test("the live profile's own gestures move and stay its own")
    func ownGesturesStayOwn() throws {
        let core = try desk()
        let own = GestureEntry.bound(.run(LuaAction(lua: "own()")))
        var home = try core.profiles.read(name: "Home")
        home.gesture?[KeyLayer.defaultName][drag] = own
        try core.profiles.write(home)
        KeepFixture.load("Home", core)
        let answer = move(core, "hyper")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        let file = try #require(core.guiConfigStore.load())
        let shared = file.gesture[KeyLayer.defaultName]
        #expect(
            shared.entries == [
                dragOnHyper: .bound(.run(LuaAction(lua: "g()")))
            ]
        )
        let saved = try core.profiles.read(name: "Home").gesture
        #expect(
            saved?[KeyLayer.defaultName].entries == [
                dragOnHyper: own, GestureKey(.tap4, [.hyper]): own,
            ]
        )
    }

    @Test("the base in use already moves nothing")
    func sameBase() throws {
        let core = try desk()
        let answer = move(core, "control+option")
        #expect(answer.data?.objectValue?["moved"] == .number(0))
        #expect(
            answer.data?.objectValue?["rule_profiles"] == .array([])
        )
    }

    @Test("unsaved edits or gestures refuse, writing nothing")
    func refuses() throws {
        let core = try desk()
        func unmoved() throws -> Bool {
            try #require(core.guiConfigStore.load()).shortcutBase
                == .standard && core.mouse.gestures.shortcutBase == .standard
        }
        #expect(
            core.execute(
                "gesture.bind",
                args: [.string("tap3"), .string("shift"), .string("x()")]
            ).isSuccess
        )
        #expect(move(core, "hyper").error?.contains("gesture") == true)
        #expect(try unmoved())
        core.execute("revert_settings", args: [])
        core.applyGestures(profile: nil, scrollProfile: nil)
        core.settingsLink.isDraftDirty = { true }
        #expect(move(core, "hyper").error == KiwiCore.unsavedDraft)
        #expect(try unmoved())
        core.settingsLink.isDraftDirty = { false }
        #expect(!move(core, "meta").isSuccess)
        #expect(!move(try KeepFixture.core(gui: false), "hyper").isSuccess)
        // Vacuity: with neither, the same call moves.
        #expect(move(core, "hyper").isSuccess)
    }

    @Test("an unkept gesture restored again no longer refuses")
    func restoredGestureAccepts() throws {
        let core = try desk()
        #expect(
            core.execute(
                "gesture.bind",
                args: [.string("tap3"), .string(""), .string("x()")]
            ).isSuccess
        )
        try #require(!move(core, "hyper").isSuccess)
        #expect(
            core.execute(
                KiwiCore.restoreGesturesCommand,
                args: [.string("trackpad")]
            ).isSuccess
        )
        let answer = move(core, "hyper")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
    }
}
