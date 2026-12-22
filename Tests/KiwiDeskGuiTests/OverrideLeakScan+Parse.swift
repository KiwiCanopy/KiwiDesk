import Foundation

extension OverrideLeakScan {
    /// Every `func` and `init` with a body, nested ones included.
    static func functions(in text: String) -> [Function] {
        let characters = Array(text)
        var found: [Function] = []
        var index = 0
        while index < characters.count {
            let name: String
            if starts(characters, at: index, "func ") {
                index += 5
                name = String(
                    characters[index...].prefix(while: isIdentifier)
                )
                index += name.count
            } else if starts(characters, at: index, "init"),
                index + 4 < characters.count,
                "(<".contains(characters[index + 4])
            {
                name = "init"
                index += 4
            } else {
                index += 1
                continue
            }
            var cursor = index
            while cursor < characters.count, characters[cursor] != "(" {
                cursor += 1
            }
            _ = SourceScan.balanced(
                characters,
                from: &cursor,
                open: "(",
                close: ")"
            )
            var signature = ""
            while cursor < characters.count,
                characters[cursor] != "{",
                characters[cursor] != "}"
            {
                signature.append(characters[cursor])
                cursor += 1
            }
            guard cursor < characters.count, characters[cursor] == "{",
                let body = SourceScan.balanced(
                    characters,
                    from: &cursor,
                    open: "{",
                    close: "}"
                )
            else { continue }
            let isAsync =
                signature.range(of: #"\basync\b"#, options: .regularExpression)
                != nil
            found.append(Function(name: name, isAsync: isAsync, body: body))
        }
        return found
    }

    /// `text` without its `defer { … }` blocks, and those blocks.
    static func withoutDefers(
        _ text: String
    ) -> (body: String, defers: [String]) {
        let characters = Array(text)
        var kept = ""
        var defers: [String] = []
        var index = 0
        while index < characters.count {
            if starts(characters, at: index, "defer") {
                var cursor = index + 5
                if let block = SourceScan.balanced(
                    characters,
                    from: &cursor,
                    open: "{",
                    close: "}"
                ) {
                    defers.append(block)
                    index = cursor
                    continue
                }
            }
            kept.append(characters[index])
            index += 1
        }
        return (kept, defers)
    }

    private static func isIdentifier(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "_"
    }

    /// Whether `word` begins at `index`, after neither an identifier
    /// character nor a `.`.
    private static func starts(
        _ characters: [Character],
        at index: Int,
        _ word: String
    ) -> Bool {
        if index > 0 {
            let before = characters[index - 1]
            if isIdentifier(before) || before == "." { return false }
        }
        return characters[index...].starts(with: word)
    }
}
