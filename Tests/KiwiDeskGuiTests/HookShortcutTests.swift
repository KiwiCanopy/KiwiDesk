import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A shortcut `init.lua` sets inside an event hook, beside a
/// `gui.json` that owns the shortcuts (#4367 ▸ Ruling): Settings does
/// not list it, and the hook alone puts it back.
@Suite("a shortcut set in an event hook (#4367)", .serialized)
@MainActor
struct HookShortcutTests {
    private static let combo = "control+option+f9"

    private func core() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-hook-\(UUID().uuidString)")
        )
        core.eventLoop.ownKeyWindow = { nil }
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "alt+h",
                        lua: "KiwiDesk.focus(\"left\")",
                        kind: .navigation
                    )
                ]
            )
        ]
        try core.guiConfigStore.save(config)
        try """
        local k = KiwiDesk
        k.on("look_change", function()
          k.bind("ctrl+alt+f9", function()
            k.set_mode("2", "monocle")
          end)
        end)
        """.write(to: core.configURL, atomically: true, encoding: .utf8)
        core.loadConfig()
        return core
    }

    /// Presses the chord; whether its action ran.
    private func works(_ core: KiwiCore) -> Bool {
        guard let chord = KeyCombo.parse(Self.combo),
            let ref = core.keys.bindings(for: KeyLayer.defaultName)[chord]
        else { return false }
        _ = core.execute("set_mode", args: [.string("2"), .string("bsp")])
        core.keys.fire(ref: ref, combo: chord)
        return core.state.workspaces[SpaceID("2")]?.mode == .monocle
    }

    private func event(_ core: KiwiCore) {
        core.bus.emit(.lookChange, data: .null, luaArgs: [])
    }

    @Test(
        "it works after the event, and again after a Save",
        arguments: [false, true]
    )
    func worksAfterTheEvent(profile: Bool) throws {
        let core = try core()
        if profile {
            try core.profiles.save(
                Profile(
                    name: "Work",
                    monitorSets: [MonitorSet(monitors: [])],
                    spaces: [SpaceID("1"), SpaceID("2")],
                    spaceModes: [:],
                    settings: TilingSettings()
                )
            )
        }
        try #require(core.isGuiManaged)
        #expect(!works(core))
        event(core)
        #expect(works(core))

        let source = try String(contentsOf: core.configURL, encoding: .utf8)
        let model = makeTestModel(core: core)
        model.reload()
        #expect(works(core))
        model.config.layers[0].bindings[0].combo = "alt+j"
        if profile {
            model.updateActiveProfile()
        } else {
            model.saveGlobals(mergingLiveSpaces: true)
        }
        #expect(model.profileWarning == nil)
        #expect(
            try String(contentsOf: core.configURL, encoding: .utf8) == source
        )
        // The Save ran init.lua again, which sets the hook alone.
        try #require(!works(core))
        event(core)
        #expect(works(core))
    }
}
