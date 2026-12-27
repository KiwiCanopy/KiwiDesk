import KiwiDeskCore
import SwiftUI

/// What the card says before its rows: why they grey, or why copies
/// are not kept, with the act that may end it.
struct ClipboardHistoryStatus: View {
    @ObservedObject var model: SettingsModel

    /// One line and its buttons.
    struct Line: Equatable {
        enum Act: Equatable {
            case retry
            case useDefaults
            case saveAgain
        }
        let text: String
        var acts: [Act] = []
    }

    var body: some View {
        if let line = Self.line(
            isOn: model.core.isClipboardOn,
            recording: model.core.clipboardRecording,
            state: model.clipboard
        ) {
            VStack(alignment: .leading, spacing: 6) {
                Text(line.text)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                if !line.acts.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(line.acts, id: \.self) { button($0) }
                    }
                }
            }
        }
        if model.core.isClipboardOn,
            let failure = model.clipboard.failure,
            failure == .change || failure == .defaults
        {
            Text(ClipboardHistoryWords.failure(failure))
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func button(_ act: Line.Act) -> some View {
        switch act {
        case .retry:
            Button(ClipboardText.tryAgain) { model.retryClipboard() }
                .settingsActionButton()
        case .useDefaults:
            Button(ClipboardHistoryWords.useDefaultsRow) {
                model.askForClipboardDefaults()
            }
            .settingsActionButton()
        case .saveAgain:
            Button(ClipboardHistoryWords.saveAgain) {
                model.saveClipboardSettingsAgain()
            }
            .settingsActionButton()
        }
    }

    static func line(
        isOn: Bool,
        recording: ClipboardRecordingState,
        state: ClipboardPageState
    ) -> Line? {
        guard isOn else {
            return Line(text: ClipboardHistoryWords.reason(.off))
        }
        if state.problem == .newerFormat {
            return Line(
                text: recording == .unavailable
                    ? ClipboardHistoryWords.newerStopped
                    : ClipboardHistoryWords.newer
            )
        }
        if state.problem != nil {
            return unreadable(recording, isKnown: state.knowsSettings)
        }
        switch recording {
        case .stopped: return Line(text: ClipboardHistoryWords.stopped)
        case .unavailable:
            return state.reason.map {
                Line(
                    text: ClipboardText.unavailable($0),
                    // The file reads again: only this opens it.
                    acts: ClipboardText.retries($0) || $0 == .settings
                        ? [.retry] : []
                )
            }
        case .readsDenied, .favoritesFillLimit:
            return ClipboardText.warning(recording, pastes: true)
                .map { Line(text: $0) }
        case .off, .opening, .recording: return nil
        }
    }

    /// Saving again needs no question where the settings are known;
    /// the defaults may delete, so theirs is the act that asks.
    private static func unreadable(
        _ recording: ClipboardRecordingState,
        isKnown: Bool
    ) -> Line {
        if recording == .unavailable {
            return Line(
                text: ClipboardText.unavailable(.settings),
                acts: [.retry, isKnown ? .saveAgain : .useDefaults]
            )
        }
        return isKnown
            ? Line(text: ClipboardHistoryWords.damaged, acts: [.saveAgain])
            : Line(text: ClipboardHistoryWords.reason(.settingsUnreadable))
    }
}
