import KiwiDeskCore
import SwiftUI

/// What stands under the Clipboard row in Sides (#4167): what the
/// history is while off, and an act on the switch that failed.
struct ClipboardSideNotes: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        if let note = Self.note(
            isOn: model.core.isClipboardOn,
            state: model.clipboard
        ) {
            VStack(alignment: .leading, spacing: 6) {
                Text(note.text)
                    .font(.caption)
                    .foregroundStyle(
                        note.isPlain ? SettingsTheme.ink3 : SettingsTheme.ink2
                    )
                    .fixedSize(horizontal: false, vertical: true)
                if note.retries {
                    Button(ClipboardText.tryAgain) {
                        model.finishClipboardDelete()
                    }
                    .settingsActionButton()
                }
            }
        }
    }

    struct Note: Equatable {
        let text: String
        /// What the history is, not something that went wrong.
        var isPlain = false
        /// Offers the delete that is still owed.
        var retries = false
    }

    static func note(isOn: Bool, state: ClipboardPageState) -> Note? {
        if state.problem == .newerFormat {
            return Note(text: ClipboardHistoryWords.newer)
        }
        if state.owesDelete {
            return Note(text: ClipboardHistoryWords.leftOver, retries: true)
        }
        // An act that a later one or a verb made true says nothing.
        switch state.failure {
        case .turnOn where !isOn, .turnOff where isOn:
            return state.failure.map {
                Note(text: ClipboardHistoryWords.failure($0))
            }
        default:
            return isOn
                ? nil
                : Note(text: ClipboardHistoryWords.offNote, isPlain: true)
        }
    }
}
