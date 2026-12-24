import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Nothing on screen names a way into a side that is off (#4166):
/// not the sheet, a sequence's hint or a printed chord.
@Suite("An off KiwiHub side is listed nowhere (#4166)")
@MainActor
struct KiwiHubOffSideListingTests {
    private func desk() throws -> KiwiCore {
        LocalizationManager.shared.select("en")
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-hublist-\(UUID().uuidString)")
        )
        let lua = try #require(LuaInterpreter())
        core.keys.lua = lua
        core.applyStructuredKeybindings(
            layers: [
                KeyLayer(
                    name: KeyLayer.defaultName,
                    bindings: [
                        KeyBinding(
                            combo: "ctrl+alt+u",
                            lua: KiwiHubSide.lastAppLua
                        ),
                        .sequence(
                            combo: "ctrl+alt+g",
                            steps: [
                                KeyBinding(
                                    combo: "w",
                                    lua: KiwiHubSide.windows.lua
                                ),
                                KeyBinding(
                                    combo: "v",
                                    lua: KiwiHubSide.view.lua
                                ),
                            ]
                        ),
                    ]
                )
            ],
            profile: nil,
            lua: lua
        )
        return core
    }

    private func turnOff(_ side: KiwiHubSide, _ core: KiwiCore) {
        core.setAppWide(persisting: false) {
            $0.kiwiHubSides = KiwiHubSides(
                order: [],
                enabled: [side.rawValue: false]
            )
        }
    }

    private func rows(
        _ core: KiwiCore,
        gestures: Bool,
        stepping: (KeyLayer) -> KeyLayer? = { $0 }
    ) throws -> [ShortcutRow] {
        let built = JumpPanelController.reference(
            core: core,
            gestures: gestures,
            dropsOpeners: false,
            stepping: stepping
        )
        let sheet = try #require(built)
        return (sheet.controls + sheet.groups).flatMap(\.rows)
            + sheet.inactive + sheet.unavailable + sheet.apps + sheet.custom
    }

    @Test("its shortcut and its sequence keys go, the others stay")
    func keys() throws {
        let core = try desk()
        func printed() -> Bool {
            ShortcutsOpenBinding.combo(
                core: core,
                lua: KiwiHubSide.lastAppLua
            ) != nil
        }
        #expect(printed())
        #expect(try rows(core, gestures: false).count == 3)
        turnOff(.windows, core)
        #expect(!printed())
        // The View side's sequence key alone is left.
        #expect(try rows(core, gestures: false).count == 1)
    }

    @Test("a key the caller adds to the layer is asked as well")
    func steppedKeys() throws {
        let core = try desk()
        func adding(_ layer: KeyLayer) -> KeyLayer {
            var layer = layer
            layer.bindings = [
                KeyBinding(combo: "w", lua: KiwiHubSide.windows.lua)
            ]
            return layer
        }
        #expect(try rows(core, gestures: false, stepping: adding).count == 1)
        turnOff(.windows, core)
        #expect(try rows(core, gestures: false, stepping: adding).isEmpty)
    }

    @Test(
        "its gestures go, the others stay",
        arguments: [
            KiwiHubSide.windows, .desktops,
        ]
    )
    func gestures(_ side: KiwiHubSide) throws {
        let core = try desk()
        func badges() throws -> Set<String> {
            Set(try rows(core, gestures: true).flatMap(\.gestures).map(\.id))
        }
        let before = try badges()
        turnOff(side, core)
        let gone = ShortcutsReferenceBuilder.reaches(
            core.mouse.gestures.resolved,
            natural: { _ in true },
            command: { _ in nil }
        ).filter { core.opensOffKiwiHubSide($0.lua) }.map(\.badge.id)
        #expect(!gone.isEmpty)
        #expect(try before.subtracting(badges()) == Set(gone))
    }
}
