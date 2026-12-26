import KiwiDeskCore
import SwiftUI

/// The questions the KiwiHub page asks before it deletes from the
/// clipboard history (#4167): one dialog, one at a time. Nothing is
/// written until its destructive button is pressed.
struct ClipboardQuestionDialog: ViewModifier {
    @ObservedObject var model: SettingsModel

    func body(content: Content) -> some View {
        let question = model.clipboard.question
        content.confirmationDialog(
            question.map(ClipboardQuestionWords.title) ?? "",
            isPresented: Binding(
                get: { model.clipboard.question != nil },
                set: { if !$0 { model.clipboard.question = nil } }
            ),
            titleVisibility: .visible,
            presenting: question
        ) { asked in
            Button(
                ClipboardQuestionWords.confirm(asked),
                role: .destructive
            ) { model.answerClipboard(asked) }
            Button(
                L("spaces.delete_confirm.cancel", "Cancel"),
                role: .cancel
            ) {}
        } message: {
            Text(ClipboardQuestionWords.message($0))
        }
    }
}

@MainActor
enum ClipboardQuestionWords {
    static func title(_ question: ClipboardQuestion) -> String {
        switch question {
        case .turnOff:
            L(
                "clipboard.ask.turn_off.title",
                "Turn off %1$@ and delete its history?",
                KiwiHubSide.clipboard.title
            )
        case .change(.historyLimit, _, _):
            L(
                "clipboard.ask.limit.title",
                "Remove the oldest items?"
            )
        case .change, .fileMoved:
            L("clipboard.ask.time.title", "Remove older items?")
        case .defaults:
            L(
                "clipboard.ask.defaults.title",
                "Use the default clipboard settings?"
            )
        }
    }

    static func confirm(_ question: ClipboardQuestion) -> String {
        switch question {
        case .turnOff(let held?, _) where held.count == 0:
            L("clipboard.ask.turn_off.confirm_empty", "Turn Off")
        case .turnOff:
            L("clipboard.ask.turn_off.confirm", "Turn Off and Delete")
        case .change, .fileMoved:
            L("clipboard.ask.change.confirm", "Remove Items")
        case .defaults:
            L("clipboard.ask.defaults.confirm", "Use Default Settings")
        }
    }

    static func message(_ question: ClipboardQuestion) -> String {
        switch question {
        case .turnOff(let held, let favorites):
            turnOff(held, favorites: favorites)
        case .change(let change, let going, let fills):
            lines(
                stricter(change, fills: fills),
                count(going) + "\n" + ClipboardClearWords.final
            )
        case .fileMoved(_, let next, let going):
            lines(goes(next), removing(going))
        case .defaults(let settings):
            defaults(settings)
        }
    }

    private static func lines(_ parts: String...) -> String {
        parts.joined(separator: "\n\n")
    }

    private static func turnOff(
        _ held: ClipboardTally?,
        favorites: Int
    ) -> String {
        guard let held else {
            return L(
                "clipboard.ask.turn_off.unreadable",
                "KiwiDesk can't read the history right now, so the number "
                    + "of items is unknown. Turning it off still deletes "
                    + "every item, favorites included, and can't be undone."
            )
        }
        guard held.count > 0 else {
            return L(
                "clipboard.ask.turn_off.empty",
                "The history is empty, so nothing is lost."
            )
        }
        return lines(
            L(
                "clipboard.ask.turn_off.message",
                "This deletes every item, favorites included, and can't be "
                    + "undone."
            ),
            favorites > 0
                ? L(
                    "clipboard.ask.turn_off.count_favorites",
                    "Items: %1$d, favorites among them: %2$d",
                    held.count,
                    favorites
                )
                : L(
                    "clipboard.ask.turn_off.count",
                    "Items: %1$d",
                    held.count
                )
        )
    }

    private static func stricter(
        _ change: ClipboardSettingChange,
        fills: Bool
    ) -> String {
        let controls = SettingsCatalog.kiwiHub
        let row: String
        let value: String
        switch change {
        case .removeAfter(let step):
            row = controls.removeAfter.text
            value = ClipboardHistoryWords.step(step)
        case .historyLimit(let limit):
            row = controls.historyLimit.text
            value = ClipboardSizes.megabytes(limit)
        case .skipLargerThan, .mergeWithin, .skipApps,
            .recordsRemoteCopies:
            assertionFailure("no question for a change that deletes nothing")
            return ""
        }
        return fills
            ? L(
                "clipboard.ask.change.message_full",
                "“%1$@” changes to %2$@. Favorites stay. They fill the "
                    + "new limit on their own, so new copies won't be kept.",
                row,
                value
            )
            : L(
                "clipboard.ask.change.message",
                "“%1$@” changes to %2$@. Favorites stay.",
                row,
                value
            )
    }

    private static func count(_ going: ClipboardTally?) -> String {
        guard let going else {
            return L(
                "clipboard.ask.change.unreadable",
                "KiwiDesk can't read the history right now. Once it can, "
                    + "items past the new setting are removed."
            )
        }
        return removing(going)
    }

    /// The count line the questions and the Clear sheet share.
    static func removing(_ going: ClipboardTally) -> String {
        L(
            "clipboard.ask.count",
            "Items to remove: %1$d (%2$@)",
            going.count,
            ClipboardSizes.bytes(going.bytes)
        )
    }

    /// Named from the settings it starts with: `init.lua` may set
    /// one of them.
    private static func defaults(_ settings: ClipboardSettings) -> String {
        let keeps =
            settings.recordsRemoteCopies
            ? L(
                "clipboard.ask.defaults.keeps_all",
                "KiwiDesk keeps new copies again, including those from "
                    + "other devices."
            )
            : L(
                "clipboard.ask.defaults.keeps",
                "KiwiDesk keeps new copies again."
            )
        return lines(keeps, goes(settings))
    }

    /// The time and the limit that will hold, and what they delete.
    private static func goes(_ settings: ClipboardSettings) -> String {
        let step = ClipboardHistoryWords.step(settings.removeAfter)
        return settings.historyLimit > 0
            ? L(
                "clipboard.ask.defaults.goes",
                "“%1$@” becomes %2$@ and “%3$@” becomes %4$@. Items "
                    + "past either one are removed. Favorites stay. This "
                    + "can't be undone.",
                SettingsCatalog.kiwiHub.removeAfter.text,
                step,
                SettingsCatalog.kiwiHub.historyLimit.text,
                ClipboardSizes.megabytes(settings.historyLimit)
            )
            : L(
                "clipboard.ask.defaults.goes_time",
                "“%1$@” becomes %2$@. Older items are removed. Favorites "
                    + "stay. This can't be undone.",
                SettingsCatalog.kiwiHub.removeAfter.text,
                step
            )
    }
}
