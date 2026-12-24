import Foundation
import KiwiDeskCore

/// What the Shortcuts filter asks of a row (#4152 ▸ lane 5b): every
/// word matches, in any order, against the row's names or its chord.
/// Modifiers match as a set, never as the drawn text, so `⌃⇧` finds
/// ⌃⌥⇧H.
struct ShortcutQuery: Equatable {
    enum Modifier: Equatable {
        case hyper
        case kind(ModifierKind)
    }

    enum Term: Equatable {
        /// `word` is the modifier's spelling, which a name may hold
        /// too; a glyph has none.
        case modifier(Modifier, side: ModifierSide?, word: String?)
        case key(String)
        case text(String)
    }

    let terms: [Term]

    var isEmpty: Bool { terms.isEmpty }

    init(_ text: String, words: ShortcutQueryWords) {
        let (tokens, open) = Self.tokens(text)
        // The last word may still be incomplete, from three letters.
        func modifier(_ at: Int) -> Modifier? {
            guard case .word(let word) = tokens[at] else {
                if case .glyph(let kind) = tokens[at] { return kind }
                return nil
            }
            if let kind = words.modifiers[word] { return kind }
            guard open, at == tokens.count - 1, word.count >= 3 else {
                return nil
            }
            return words.modifiers.keys.sorted()
                .first { $0.hasPrefix(word) }
                .flatMap { words.modifiers[$0] }
        }
        func whole(_ token: Token) -> Bool {
            switch token {
            case .glyph: true
            case .key: false
            case .word(let word): words.modifiers[word] != nil
            }
        }
        let held = tokens.contains(where: whole)
        var terms: [Term] = []
        var side: ModifierSide?
        for (at, token) in tokens.enumerated() {
            if let kind = modifier(at) {
                var spelled: String?
                if case .word(let word) = token { spelled = word }
                terms.append(.modifier(kind, side: side, word: spelled))
                side = nil
                continue
            }
            switch token {
            case .glyph: break
            case .key(let key): terms.append(.key(key))
            case .word(let word):
                if let named = words.sides[word], at + 1 < tokens.count,
                    modifier(at + 1) != nil
                {
                    side = named
                } else if held, Self.namesKey(word) {
                    // Beside a modifier a key's name is that key.
                    terms.append(.key(word))
                } else {
                    terms.append(.text(word))
                }
            }
        }
        self.terms = terms
    }

    /// Whether a row holding `names` and the chord `combo` stays.
    func matches(
        names: [String],
        combo: KeyCombo?,
        layoutChar: (UInt32) -> String? = LayoutKeyGlyph.char
    ) -> Bool {
        let keys = combo.map { Self.keyNames($0, layoutChar) } ?? []
        return terms.allSatisfy { term in
            switch term {
            case .modifier(let kind, let side, let word):
                if let combo, Self.holds(combo, kind, side) { return true }
                guard side == nil, let word else { return false }
                return Self.named(word, in: names)
            case .key(let key):
                return keys.contains(key)
            case .text(let word):
                return keys.contains(word) || Self.named(word, in: names)
            }
        }
    }

    private static func named(_ word: String, in names: [String]) -> Bool {
        names.contains { $0.searchMatches(word) }
    }

    private static func holds(
        _ combo: KeyCombo,
        _ modifier: Modifier,
        _ side: ModifierSide?
    ) -> Bool {
        guard case .kind(let kind) = modifier else {
            return combo.modifiers.contains(.hyper)
        }
        guard combo.modifiers.contains(kind.plain) else { return false }
        return side == nil || combo.modifiers.side(of: kind) == side
    }

    /// The key as drawn on the active layout, and its spelled names;
    /// a tap has no key.
    private static func keyNames(
        _ combo: KeyCombo,
        _ layoutChar: (UInt32) -> String?
    ) -> Set<String> {
        guard !combo.isTap else { return [] }
        let bare = KeyCombo(keyCode: combo.keyCode, modifiers: [])
        var names = Set(
            KeyCombo.keyCodes.filter {
                $0.value == combo.keyCode && $0.key.count > 1
            }
            .keys
        )
        names.insert(
            fold(ComboSymbols.render(bare, layoutChar: layoutChar))
        )
        return names
    }

    private static func namesKey(_ word: String) -> Bool {
        word.count == 1 || KeyCombo.keyCodes[word] != nil
    }

    static func fold(_ text: String) -> String {
        text.folding(
            options: [
                .caseInsensitive, .diacriticInsensitive, .widthInsensitive,
            ],
            locale: nil
        )
    }
}

/// The spellings a query reads as a modifier or a side: English in
/// every language, beside the catalog's own.
struct ShortcutQueryWords: Equatable {
    /// Folded word to modifier.
    var modifiers: [String: ShortcutQuery.Modifier]
    var sides: [String: ModifierSide]

    static let english = ShortcutQueryWords(
        modifiers: KeyCombo.modifierWords
            .mapValues(ShortcutQuery.Modifier.kind)
            .merging(["hyper": .hyper]) { kind, _ in kind },
        sides: ["left": .left, "right": .right]
    )
}

// MARK: - Reading the text

extension ShortcutQuery {
    private enum Token: Equatable {
        case glyph(Modifier)
        case word(String)
        case key(String)
    }

    private static let glyphs: [Character: Modifier] = {
        var out = [Character(ComboSymbols.hyperGlyph): Modifier.hyper]
        for kind in ModifierKind.allCases {
            out[Character(ComboSymbols.glyph(of: kind))] = .kind(kind)
        }
        return out
    }()

    /// The tokens, and whether the last one may still be typed on.
    /// Spaces, "+" and "-" separate words; a "+" or "-" alone, or
    /// straight after a glyph, is the key itself.
    private static func tokens(_ text: String) -> ([Token], open: Bool) {
        let chars = Array(text)
        var out: [Token] = []
        var word = ""
        func flush() {
            if !word.isEmpty { out.append(.word(fold(word))) }
            word = ""
        }
        for (at, char) in chars.enumerated() {
            if let kind = glyphs[char] {
                flush()
                out.append(.glyph(kind))
            } else if char.isWhitespace {
                flush()
            } else if char == "+" || char == "-" {
                let before = at > 0 ? chars[at - 1] : " "
                let after = at + 1 < chars.count ? chars[at + 1] : " "
                let alone =
                    after.isWhitespace
                    && (before.isWhitespace || before == "+")
                flush()
                if glyphs[before] != nil || alone {
                    out.append(.key(String(char)))
                }
            } else {
                word.append(char)
            }
        }
        let open = !word.isEmpty
        flush()
        return (out, open)
    }
}
