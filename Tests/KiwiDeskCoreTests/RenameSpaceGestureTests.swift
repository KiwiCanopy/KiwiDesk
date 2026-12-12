import Foundation
import Testing

@testable import KiwiDeskCore

/// A Space rename carries the trackpad gestures that name the
/// Space, as it carries the keyboard shortcuts (#3855).
@Suite("Space rename carries gestures")
struct RenameSpaceGestureTests {
    private func action(_ verb: String, _ space: String) -> LuaAction {
        LuaAction(
            lua: "KiwiDesk.\(verb)(\(SpaceLuaArg.quote(space)))",
            kind: .navigation
        )
    }

    @Test("a rename reaches a shortcut and every gesture naming it")
    func carriesShortcutAndGestures() {
        let tap = GestureKey(.tap3)
        let swipe = GestureKey(.swipe3, [.control, .option])
        let other = GestureKey(.tap4)
        var config = GuiConfig()
        config.spaces = [SpaceID("Mail"), SpaceID("Web")]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "alt+1",
                        lua: action("focus_space", "Mail").lua,
                        kind: .navigation
                    )
                ]
            )
        ]
        config.gesture = LayerGestures(
            defaultLayer: GestureMap([
                tap: .bound(.run(action("focus_space", "Mail"))),
                swipe: .bound(
                    .split([
                        .up: action("move_to_space", "Mail"),
                        .down: action("focus_space", "Web"),
                    ])
                ),
                other: .bound(.run(action("focus_space", "Web"))),
            ])
        )
        let ok = config.renameSpace(
            from: SpaceID("Mail"),
            to: SpaceID("Post")
        )
        #expect(ok)
        #expect(
            config.layers[0].bindings.map(\.lua)
                == [action("focus_space", "Post").lua]
        )
        let map = config.gesture[KeyLayer.defaultName]
        #expect(map[tap] == .bound(.run(action("focus_space", "Post"))))
        #expect(
            map[swipe]
                == .bound(
                    .split([
                        .up: action("move_to_space", "Post"),
                        .down: action("focus_space", "Web"),
                    ])
                )
        )
        #expect(map[other] == .bound(.run(action("focus_space", "Web"))))
    }

    @Test("a rename reaches a gesture on a layer other than default")
    func carriesOtherLayers() {
        let tap = GestureKey(.tap3)
        var config = GuiConfig()
        config.spaces = [SpaceID("Mail")]
        var gesture = LayerGestures()
        gesture["Coding"] = GestureMap([
            tap: .bound(.run(action("focus_space", "Mail")))
        ])
        config.gesture = gesture
        config.renameSpace(from: SpaceID("Mail"), to: SpaceID("Post"))
        #expect(
            config.gesture["Coding"][tap]
                == .bound(.run(action("focus_space", "Post")))
        )
    }
}
