import KiwiDeskCore
import SwiftUI

/// What stands under the Clipboard row in Sides (#4167): what the
/// history is while off, and an act on the switch that failed.
struct ClipboardSideNotes: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        if let text = Self.text(
            isOn: model.core.isClipboardOn,
            owesDelete: model.core.owesClipboardDelete,
            state: model.clipboard
        ) {
            VStack(alignment: .leading, spacing: 6) {
                Text(text)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                if text == ClipboardHistoryWords.leftOver {
                    Button(ClipboardText.tryAgain) {
                        model.finishClipboardDelete()
                    }
                    .settingsActionButton()
                }
            }
        }
    }

    static func text(
        isOn: Bool,
        owesDelete: Bool,
        state: ClipboardPageState
    ) -> String? {
        if state.problem == .newerFormat { return ClipboardHistoryWords.newer }
        if owesDelete { return ClipboardHistoryWords.leftOver }
        // An act that a later one or a verb made true says nothing.
        switch state.failure {
        case .turnOn where !isOn, .turnOff where isOn:
            return state.failure.map(ClipboardHistoryWords.failure)
        default: return isOn ? nil : ClipboardHistoryWords.offNote
        }
    }
}
