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
            for word in list.split(whereSeparator: ",、，".contains) {
                let folded = ShortcutQuery.fold(
                    word.trimmingCharacters(in: .whitespaces)
                )
                if !folded.isEmpty { words.modifiers[folded] = .kind(kind) }
            }
        }
        words.modifiers[ShortcutQuery.fold(HyperKeyWords.keyName)] = .hyper
        words.sides[
            ShortcutQuery.fold(L("monitors.split.left", "Left"))
        ] = .left
        words.sides[
            ShortcutQuery.fold(L("monitors.split.right", "Right"))
        ] = .right
        return words
    }
}
