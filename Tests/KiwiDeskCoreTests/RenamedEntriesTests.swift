import Foundation
import Testing

@testable import KiwiDeskCore

/// What a profile saved as new after a rename gets for a shortcut the
/// page does not show (#4441).
@Suite("a new profile's shortcuts after a rename (#4441)")
struct RenamedEntriesTests {
    private static func row(_ space: String, _ chord: String) -> KeyBinding {
        KeyBinding(
            combo: chord,
            lua: "KiwiDesk.focus_space(\"\(space)\")",
            kind: .navigation
        )
    }

    /// The chords of the new profile Copy, which has `rows` of its own,
    /// after the page's 5 became Five.
    private func copy(_ rows: [KeyBinding]) -> Set<String> {
        let desk = KeyDesk(
            base: KeyDesk.layers([]),
            overrides: [
                ("Work", nil),
                (
                    "Copy",
                    KeyLayerOverride(layers: [
                        KeyLayer(name: KeyLayer.defaultName, bindings: rows)
                    ])
                ),
            ]
        )
        var was = GuiConfig()
        was.spaces = ["5"]
        was.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [Self.row("5", "ctrl+alt+5")]
            )
        ]
        var page = was
        let renamed = page.renameSpace(from: "5", to: "Five")
        #expect(renamed)
        var record = RenameRecord()
        record.log(space: "5", to: "Five", from: was, to: page)
        var files = desk.snapshot
        files.give(
            RenamedEntries(page: page, was: was, record: record),
            to: "Copy"
        )
        return Set(
            files.keyLayers.rows(for: "Copy").map {
                "\($0.binding.combo) \($0.binding.lua)"
            }
        )
    }

    private func text(_ space: String, _ chord: String) -> String {
        "\(chord) \(Self.row(space, chord).lua)"
    }

    @Test("a shortcut the page does not show takes the new name")
    func hiddenRowIsRenamed() {
        #expect(
            copy([Self.row("5", "ctrl+alt+x")])
                == [text("Five", "ctrl+alt+x")]
        )
    }

    /// One navigation action keeps one key, the one on the page.
    @Test("it goes where the page shows that action on another key")
    func hiddenRowGivesWay() {
        #expect(
            copy([Self.row("5", "ctrl+alt+5"), Self.row("5", "ctrl+alt+x")])
                == [text("Five", "ctrl+alt+5")]
        )
    }
}
