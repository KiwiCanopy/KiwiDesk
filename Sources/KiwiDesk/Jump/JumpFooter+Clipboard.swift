import AppKit
import KiwiDeskCore

/// What the Clipboard side's footer reads of it (#4167).
struct ClipboardFooterState: Equatable {
    /// The rows a ⌘ digit reaches.
    var numbered = 0
    var hasItems = false
    /// Files is on, so its type can be stepped.
    var showsFiles = false
    var isFavorite = false
    /// Without the Accessibility grant ↩ copies, and says so.
    var pastes = true

    init(_ side: ClipboardSide) {
        numbered = min(side.list?.rows.count ?? 0, JumpList.numbered)
        hasItems = side.list?.items.isEmpty == false
        showsFiles = side.filters.kinds.contains(.files)
        isFavorite = side.list?.selected?.item.isFavorite ?? false
        pastes = side.pastes
    }
}

/// One Clipboard hint and the press its words name, which lights it
/// where the held keys press the same (#3667).
struct ClipboardHint {
    let text: String
    /// Nil for the side switch, which `JumpFooter.lit` lights.
    var names: ClipboardKey?
    var keys: [UInt16] = []
    /// For a key read by the letter it types.
    var letter: String?
}

extension JumpFooter {
    /// ↩ and ⇧↩ never shed; the rest go from the end, the side
    /// switch first.
    var clipboardEntries: [ClipboardHint] {
        let next = [sideHint(now)].compactMap { $0 }
            .map { ClipboardHint(text: $0) }
        guard let clipboard else { return next }
        var filters = [ClipboardHint(text: ClipboardText.hintFilter("←→"))]
        if clipboard.showsFiles {
            filters.append(
                ClipboardHint(
                    text: ClipboardText.hintFileType("⌥←→"),
                    names: .fileType(1),
                    keys: [JumpKey.right]
                )
            )
        }
        guard clipboard.numbered > 0 else {
            return (clipboard.hasItems ? filters : []) + next
        }
        return clipboardPicks(clipboard) + [
            ClipboardHint(
                text: clipboard.isFavorite
                    ? ClipboardText.hintUnfavorite("⌘D")
                    : ClipboardText.hintFavorite("⌘D"),
                names: .favorite,
                letter: "d"
            ),
            ClipboardHint(
                text: ClipboardText.hintDelete("⌘⌫"),
                names: .delete,
                keys: [JumpKey.backspace]
            ),
        ] + filters + [clipboardDigits(clipboard)] + next
    }

    private func clipboardPicks(
        _ clipboard: ClipboardFooterState
    ) -> [ClipboardHint] {
        let enter = [JumpKey.returnKey]
        let copiesPlain =
            clipboard.pastes && modifiers.isSuperset(of: [.shift, .option])
        let plain = ClipboardHint(
            text: copiesPlain
                ? ClipboardText.hintCopyPlain("⇧⌥↩")
                : clipboard.pastes
                    ? ClipboardText.hintPastePlain("⌥↩")
                    : ClipboardText.hintCopyPlain("⌥↩"),
            names: .pick(ClipboardPress(copies: copiesPlain, plain: true)),
            keys: enter
        )
        guard clipboard.pastes else {
            return [
                ClipboardHint(
                    text: ClipboardText.hintCopy("↩"),
                    names: .pick(ClipboardPress()),
                    keys: enter
                ), plain,
            ]
        }
        return [
            ClipboardHint(
                text: ClipboardText.hintPaste("↩"),
                names: .pick(ClipboardPress()),
                keys: enter
            ),
            ClipboardHint(
                text: ClipboardText.hintCopy("⇧↩"),
                names: .pick(ClipboardPress(copies: true)),
                keys: enter
            ), plain,
        ]
    }

    private func clipboardDigits(
        _ clipboard: ClipboardFooterState
    ) -> ClipboardHint {
        let plain = modifiers.isSuperset(of: [.command, .option])
        let count = clipboard.numbered
        let chord =
            (plain ? "⌥⌘" : "⌘") + (count > 1 ? "1–\(count)" : "1")
        return ClipboardHint(
            text: clipboard.pastes
                ? ClipboardText.hintQuickPaste(chord)
                : ClipboardText.hintQuickCopy(chord),
            names: .quick(0, plain: plain),
            keys: Self.digitKeys(count)
        )
    }

    var clipboardKeeps: Int {
        guard let clipboard, clipboard.numbered > 0 else { return 0 }
        return clipboard.pastes ? 2 : 1
    }

    var clipboardLit: Set<Int> {
        let entries = clipboardEntries
        return Set(entries.indices.filter { acts(entries[$0]) })
    }

    private func acts(_ hint: ClipboardHint) -> Bool {
        guard let names = hint.names else { return false }
        if let letter = hint.letter {
            // As the panel reads it: ⌘ still held counts.
            let read = JumpKey.clipboard(
                letter: letter,
                modifiers: modifiers.union(now.intersection(.command)),
                undoes: false
            )
            return read == .clipboard(names) && !isTaken(letter: letter)
        }
        guard let key = hint.keys.first, !isTaken(hint.keys) else {
            return false
        }
        return press(key) == .clipboard(names)
    }
}
