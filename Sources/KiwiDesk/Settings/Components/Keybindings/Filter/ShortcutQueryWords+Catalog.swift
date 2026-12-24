import Foundation
import KiwiDeskCore

extension ShortcutQueryWords {
    /// English and the picked language's own words, read once per
    /// query so a language change is heard.
    @MainActor static var current: ShortcutQueryWords {
        var words = english
        let own: [(ModifierKind, String)] = [
            (
                .control,
                L("shortcuts.filter.words.control", "control, ctrl")
            ),
            (
                .option,
                L("shortcuts.filter.words.option", "option, opt, alt")
            ),
            (.shift, L("shortcuts.filter.words.shift", "shift")),
            (
                .command,
                L("shortcuts.filter.words.command", "command, cmd")
            ),
        ]
        for (kind, list) in own {
            for word in spellings(list) {
                words.modifiers[word] = .kind(kind)
            }
        }
        words.modifiers[ShortcutQuery.fold(HyperKeyWords.keyName)] = .hyper
        // Every form a side takes beside a modifier, the chord's own
        // short one (`chord.side.*`) included.
        for word in spellings(L("shortcuts.filter.words.left", "left")) {
            words.sides[word] = .left
        }
        for word in spellings(L("shortcuts.filter.words.right", "right")) {
            words.sides[word] = .right
        }
        return words
    }

    private static func spellings(_ list: String) -> [String] {
        list.split(whereSeparator: ",、，".contains)
            .map {
                ShortcutQuery.fold($0.trimmingCharacters(in: .whitespaces))
            }
            .filter { !$0.isEmpty }
    }
}
