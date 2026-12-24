import Foundation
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

    /// French and Spanish write the side after the modifier; there it
    /// may as well be the arrow or part of a name.
    @Test("a side after a modifier is the side, the arrow or a name")
    func trailingSide() {
        var words = ShortcutQueryWords.english
        words.sides["droite"] = .right
        #expect(found("cmd droite", words: words) == ["Zoom reset"])
        #expect(found("ctrl droite", words: words) == ["Focus next Space"])
        #expect(found("shift droite", words: words).isEmpty)
        let named = ShortcutQuery("cmd droite", words: words)
        #expect(
            named.matches(
                names: ["Aller à droite"],
                combo: KeyCombo.parse("command+j"),
                layoutChar: { _ in nil }
            )
        )
    }

    @Test("an accented letter is a key of its own")
    func accentedKey() {
        func holds(_ text: String, _ drawn: String) -> Bool {
            ShortcutQuery(text, words: .english).matches(
                names: ["Focus"],
                combo: KeyCombo.parse("control+j"),
                layoutChar: { _ in drawn }
            )
        }
        #expect(holds("⌃ö", "Ö"))
        #expect(holds("⌃ß", "ß"))
        #expect(!holds("⌃ö", "O"))
        #expect(!holds("⌃o", "Ö"))
    }

    @Test("one sign of Chinese, Japanese or Korean is a word")
    func ideographIsAWord() {
        for (sign, name) in [
            ("左", "左のウインドウ"),
            ("창", "왼쪽 창"),
        ] {
            #expect(
                ShortcutQuery("⌃ " + sign, words: .english).matches(
                    names: [name],
                    combo: KeyCombo.parse("control+j"),
                    layoutChar: { _ in nil }
                )
            )
        }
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

    /// The word a chord is drawn with must find it.
    @Test("every catalog reads the side its own chords draw")
    @MainActor func drawnSidesAreRead() {
        defer { LocalizationManager.shared.select("en") }
        let locales = LocaleCatalog.availableLocales() + ["en"]
        #expect(locales.count > 10)
        for locale in locales {
            LocalizationManager.shared.select(locale)
            let words = ShortcutQueryWords.current
            for (drawn, side) in [
                (L("chord.side.left", "Left%1$@", ""), ModifierSide.left),
                (L("chord.side.right", "Right%1$@", ""), .right),
            ] {
                let word = ShortcutQuery.fold(
                    drawn.trimmingCharacters(in: .whitespaces)
                )
                #expect(words.sides[word] == side, "\(locale): \(drawn)")
            }
        }
    }

    @Test("blank text asks nothing")
    func blank() {
        #expect(ShortcutQuery("  ", words: .english).isEmpty)
    }
}
