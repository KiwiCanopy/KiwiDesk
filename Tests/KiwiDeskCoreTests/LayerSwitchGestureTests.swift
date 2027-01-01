import Foundation
import Testing

@testable import KiwiDeskCore

/// A gesture that switches to a keybinding layer follows the layer's
/// rename and goes dead with its delete, as a shortcut does (#4510).
@Suite("Gestures that switch to a layer (#4510)")
struct LayerSwitchGestureTests {
    private let tap = GestureKey(.tap4)
    private let free = GestureKey(.tap5)
    private let swipe = GestureKey(.swipe3, [.option])
    private let home = KeyLayer.defaultName

    private func to(_ layer: String) -> LuaAction {
        LuaAction(lua: KeyLayerEdits.switchLua(layer), kind: .navigation)
    }

    private func on(_ key: GestureKey, _ entry: GestureEntry)
        -> LayerGestures
    {
        LayerGestures([home: GestureMap([key: entry])])
    }

    private func split(_ arms: [GestureDirection: LuaAction])
        -> GestureEntry
    {
        .bound(.split(GestureSplit(arms: arms)))
    }

    @Test("a rename carries a tap and a direction, on every layer")
    func rename() {
        let maps = LayerGestures([
            home: GestureMap([tap: .bound(.run(to("Resize")))]),
            "Resize": GestureMap([
                swipe: split([.up: to("Resize"), .down: to("Other")])
            ]),
        ])
        let after = maps.renaming("Resize", to: "Size")
        #expect(after[home][tap] == .bound(.run(to("Size"))))
        #expect(
            after["Size"][swipe]
                == split([.up: to("Size"), .down: to("Other")])
        )
        #expect(after["Resize"].isEmpty)
    }

    @Test("two layers can trade names")
    func trade() {
        let maps = on(swipe, split([.up: to("A"), .down: to("B")]))
        let after = maps.renaming(["A": "B", "B": "A"])
        #expect(after[home][swipe] == split([.up: to("B"), .down: to("A")]))
    }

    @Test("a delete turns the gesture off, never back to its seed")
    func delete() {
        #expect(GestureSeeds.seeds(on: .standard, layer: home)[tap] != nil)
        let seeded = on(tap, .bound(.run(to("Resize"))))
        #expect(
            seeded.removing("Resize", over: .standard) == on(tap, .unbound)
        )
        let unseeded = on(free, .bound(.run(to("Resize"))))
        #expect(unseeded.removing("Resize", over: .standard).isEmpty)
        let arms = on(swipe, split([.up: to("Resize"), .down: to("B")]))
        #expect(
            arms.removing("Resize", over: .standard)
                == on(swipe, split([.down: to("B")]))
        )
    }

    private func delete(
        base: LayerGestures,
        own: LayerGestures?,
        fromBase: Bool
    ) -> (base: LayerGestures, own: LayerGestures?) {
        LayerGestures.removing(
            ["Resize"],
            base: base,
            own: own,
            fromBase: fromBase,
            shortcutBase: .standard
        )
    }

    @Test("a delete from one profile turns the shared gesture off there")
    func deleteHere() {
        let base = on(free, .bound(.run(to("Resize"))))
        let after = delete(base: base, own: nil, fromBase: false)
        #expect(after.base == base)
        #expect(after.own == on(free, .unbound))
        // A gesture of the profile's own on that key stays.
        let own = on(free, .bound(.run(to("B"))))
        let kept = delete(base: base, own: own, fromBase: false)
        #expect(kept.own == own)
    }

    /// The profile may join either again, where its own map is gone.
    /// An entry of its own there goes too, and hides no shared switch.
    @Test(
        "two layers deleted here are off on each other's gestures",
        arguments: [
            nil, GestureEntry.unbound,
            .bound(.run(LuaAction(lua: "y()"))),
        ]
    )
    func deleteTwoHere(mine: GestureEntry?) {
        let base = LayerGestures([
            "A": GestureMap([free: .bound(.run(to("B")))]),
            "B": GestureMap([free: .bound(.run(to("A")))]),
        ])
        let after = LayerGestures.removing(
            ["A", "B"],
            base: base,
            own: mine.map { LayerGestures(["A": GestureMap([free: $0])]) },
            fromBase: false,
            shortcutBase: .standard
        )
        #expect(after.base == base)
        #expect(
            after.own
                == LayerGestures([
                    "A": GestureMap([free: .unbound]),
                    "B": GestureMap([free: .unbound]),
                ])
        )
    }

    @Test("a profile's own switch never hands its key to the shared one")
    func deleteOverBase() {
        let base = on(free, .bound(.run(to("B"))))
        let own = on(free, .bound(.run(to("Resize"))))
        let after = delete(base: base, own: own, fromBase: true)
        #expect(after.base == base)
        #expect(after.own == on(free, .unbound))
    }

    @Test("a delete from every profile leaves no mark behind")
    func deleteEverywhere() {
        let base = on(free, .bound(.run(to("Resize"))))
        let after = delete(
            base: base,
            own: on(free, .unbound),
            fromBase: true
        )
        #expect(after.base.isEmpty)
        #expect(after.own == nil)
    }

    @Test("a revert brings back the switches alone")
    func restore() {
        let saved = LayerGestures([
            home: GestureMap([
                tap: .bound(.run(to("Resize"))),
                swipe: split([.up: to("Resize"), .down: to("B")]),
            ])
        ])
        var draft = saved.removing("Resize", over: .standard)
            .removing("B", over: .standard)
        #expect(draft[home][swipe] == nil)
        draft = draft.restoringSwitches(to: "Resize", from: saved, on: [home])
        #expect(draft[home][tap] == .bound(.run(to("Resize"))))
        #expect(draft[home][swipe] == split([.up: to("Resize")]))
        draft = draft.restoringSwitches(to: "B", from: saved, on: [home])
        #expect(draft == saved)
    }

    @Test("a revert leaves a gesture that was given another action")
    func restoreKeepsAnEdit() {
        let saved = on(tap, .bound(.run(to("Resize"))))
        let draft = on(tap, .bound(.run(to("B"))))
        #expect(
            draft.restoringSwitches(to: "Resize", from: saved, on: [home])
                == draft
        )
    }
}

extension LayerSwitchGestureTests {
    /// The decoder refuses a split with an arm on an axis that has a
    /// family, and the whole file with it.
    @Test("a revert never stores a split the files refuse")
    func restoreKeepsOneSpelling() throws {
        let saved = on(swipe, split([.up: to("Resize"), .left: to("B")]))
        let draft = on(
            swipe,
            .bound(
                .split(
                    GestureSplit(
                        axes: [.upDown: .space],
                        arms: [.left: to("B")]
                    )
                )
            )
        )
        let back = draft.restoringSwitches(
            to: "Resize",
            from: saved,
            on: [home]
        )
        #expect(back == draft)
        let data = try JSONEncoder().encode(back)
        #expect(
            try JSONDecoder().decode(LayerGestures.self, from: data) == back
        )
    }

    @Test("a revert leaves a layer off the page alone")
    func restoreKeepsToThePage() {
        let saved = LayerGestures([
            "Other": GestureMap([tap: .bound(.run(to("Resize")))])
        ])
        #expect(
            LayerGestures().restoringSwitches(
                to: "Resize",
                from: saved,
                on: [home, "Resize"]
            ).isEmpty
        )
    }

    @Test("a layer's own gestures are no switch from another layer")
    func switchesFromOthers() {
        let own = LayerGestures([
            "Resize": GestureMap([free: .bound(.run(to("Resize")))])
        ])
        #expect(!own.switches(to: "Resize"))
        let other = on(swipe, split([.up: to("Resize")]))
        #expect(other.switches(to: "Resize"))
        #expect(!other.switches(to: "B"))
    }
}

extension LayerCommandsTests {
    private static let tap = GestureKey(.tap5)

    /// What the running maps and `profile`'s files have on the tap.
    private static func lua(_ core: KiwiCore, _ profile: String) throws
        -> (live: String?, stored: String?)
    {
        func run(_ maps: LayerGestures) -> String? {
            guard
                case .run(let action)? =
                    maps[KeyLayer.defaultName][tap]?.action
            else { return nil }
            return action.lua
        }
        let gestures = core.mouse.gestures
        let files = try #require(core.ruleReachSnapshot())
        return (
            run(gestures.base.overlaid(by: gestures.profileOverride)),
            run(
                files.storedGestureBase.overlaid(
                    by: files.gestures.gestureOverride(for: profile)
                )
            )
        )
    }

    /// "Resize" shared, a tap that switches to it in the shared maps.
    private static func switching() throws -> KiwiCore {
        let core = try core()
        #expect(run(core, "layer.add", "Resize").isSuccess)
        var config = try #require(core.guiConfigStore.load())
        config.gesture[KeyLayer.defaultName][tap] = .bound(
            .run(
                LuaAction(
                    lua: KeyLayerEdits.switchLua("Resize"),
                    kind: .navigation
                )
            )
        )
        try core.saveGuiConfig(config, keepingLiveModesExcept: [])
        #expect(try lua(core, "Work").live != nil)
        return core
    }

    @Test("a rename reaches the gesture, in the files and running")
    func renameCarriesTheGesture() throws {
        let core = try Self.switching()
        #expect(Self.run(core, "layer.rename", "Resize", "Size").isSuccess)
        let size = KeyLayerEdits.switchLua("Size")
        #expect(try Self.lua(core, "Work") == (size, size))
        #expect(try Self.lua(core, "Home").stored == size)
    }

    @Test("a delete turns the gesture off where the layer goes")
    func deleteDropsTheGesture() throws {
        let core = try Self.switching()
        #expect(Self.run(core, "layer.delete", "Resize").isSuccess)
        #expect(try Self.lua(core, "Work") == (nil, nil))
        let kept = KeyLayerEdits.switchLua("Resize")
        #expect(try Self.lua(core, "Home").stored == kept)
        let every = Self.run(core, "layer.delete", "Resize", "every_profile")
        #expect(every.isSuccess)
        #expect(try Self.lua(core, "Home").stored == nil)
    }
}
