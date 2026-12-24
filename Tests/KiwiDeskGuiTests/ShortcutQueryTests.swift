import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What the Shortcuts filter's text finds (#4152): words in any
/// order, modifiers as a set.
@Suite("Shortcut query (#4152)")
struct ShortcutQueryTests {
    private static let rows: [(name: String, combo: String?)] = [
        ("Focus left", "control+option+h"),
        ("Swap left", "control+option+shift+h"),
        ("Focus next Space", "control+option+right"),
        ("Go to Space 1", "option+1"),
        ("Undo layout change", nil),
        ("Show Hyper help", "hyper+k"),
        ("Zoom in", "command+minus"),
        ("Zoom reset", "rcmd+0"),
        ("Focus window switcher", "control+option+space"),
    ]

    /// The rows `text` finds, by name.
    private func found(
        _ text: String,
        words: ShortcutQueryWords = .english
    ) -> [String] {
        let query = ShortcutQuery(text, words: words)
        return Self.rows.filter { row in
            query.matches(
                names: [row.name],
                combo: row.combo.flatMap { KeyCombo.parse($0) },
                // Never the host's keyboard.
                layoutChar: { _ in nil }
            )
        }
        .map(\.name)
    }

    @Test("the fixture's chords parse")
    func fixtureParses() {
        for row in Self.rows {
            guard let combo = row.combo else { continue }
            #expect(KeyCombo.parse(combo) != nil, "\(combo)")
        }
    }

    @Test("modifiers match as a set, not as the drawn run")
    func modifiersAreASet() {
        #expect(found("⌃⇧") == ["Swap left"])
        #expect(
            found("⌃⌥") == [
                "Focus left", "Swap left", "Focus next Space",
                "Focus window switcher",
            ]
        )
        #expect(found("⇧ ⌃") == found("⌃⇧"))
    }

    @Test(
        "a chord is found however it is written",
        arguments: ["⌃⌥H", "ctrl alt h", "control+option+h", "Opt-Ctrl-H"]
    )
    func chordSpellings(_ text: String) {
        #expect(found(text) == ["Focus left", "Swap left"])
    }

    /// "ctrl alt h" finds no name holding an h, and "space" beside a
    /// modifier is the key.
    @Test("beside a modifier a key's name means the key")
    func keyWordsBesideAModifier() {
        #expect(found("ctrl alt space") == ["Focus window switcher"])
        #expect(found("⌥ 1") == ["Go to Space 1"])
        #expect(found("space").contains("Go to Space 1"))
        #expect(found("space").contains("Focus window switcher"))
    }

    @Test("a name's words match in any order, beside a chord too")
    func namesAndChords() {
        #expect(found("left focus") == ["Focus left"])
        #expect(
            found("focus ⌃⌥") == [
                "Focus left", "Focus next Space", "Focus window switcher",
            ]
        )
        #expect(found("undo") == ["Undo layout change"])
        #expect(found("undo ⌥").isEmpty)
    }

    @Test("a dash or plus is the key only alone or after a glyph")
    func dashAndPlus() {
        #expect(found("⌘-") == ["Zoom in"])
        #expect(found("cmd -") == ["Zoom in"])
        #expect(found("⌘").contains("Zoom reset"))
        #expect(found("zoom-in") == ["Zoom in"])
    }

    @Test("the last word may be an unfinished modifier")
    func unfinishedModifier() {
        #expect(found("opti") == found("option"))
        #expect(!found("option").isEmpty)
        // Not the last word, so it is no modifier.
        #expect(found("opti left").isEmpty)
        // Two letters are not enough.
        #expect(found("co").isEmpty)
    }

    @Test("Hyper is ✦ or a name, never the four modifiers")
    func hyper() {
        #expect(found("hyper") == ["Show Hyper help"])
        #expect(found("✦") == ["Show Hyper help"])
        #expect(found("✦k") == ["Show Hyper help"])
        #expect(found("⌃⌥⇧⌘").isEmpty)
    }

    @Test("a side before a modifier finds only shortcuts keeping it")
    func sides() {
        #expect(found("right cmd") == ["Zoom reset"])
        #expect(found("left cmd").isEmpty)
        #expect(found("right") == ["Focus next Space"])
    }

    @Test("a lone letter is a key or part of a name")
    func loneLetter() {
        #expect(found("k").contains("Show Hyper help"))
        #expect(found("z") == ["Zoom in", "Zoom reset"])
    }

    @Test("a catalog's words join the English ones")
    @MainActor func catalogWords() {
        defer { LocalizationManager.shared.select("en") }
        LocalizationManager.shared.select("de")
        let words = ShortcutQueryWords.current
        #expect(words.sides["links"] == .left)
        for (word, kind) in ShortcutQueryWords.english.modifiers {
            #expect(words.modifiers[word] == kind, "\(word)")
        }
    }

    @Test("blank text asks nothing")
    func blank() {
        #expect(ShortcutQuery("  ", words: .english).isEmpty)
    }
}
