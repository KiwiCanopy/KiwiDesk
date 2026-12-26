import KiwiDeskCore
import SwiftUI

/// The clipboard history's settings (#4167), directly under the
/// Sides card that switches it. Always drawn, so what a history keeps
/// can be read before it is on; greyed while off, since off stores
/// nothing.
struct ClipboardHistoryCard: View {
    @ObservedObject var model: SettingsModel
    @State private var clearRequest: ClipboardClearRequest?

    var body: some View {
        SettingsSection(
            SettingsCatalog.kiwiHub.clipboardHistory,
            caption: ClipboardHistoryWords.caption,
            liveNote: LiveSettingNote.text
        ) {
            ClipboardHistoryStatus(model: model)
            ForEach(KiwiHubRowOrder.clipboard, id: \.id) { key in
                if key == .clipboard(.clear) { Divider() }
                row(key)
            }
        }
        .onAppear { model.refreshClipboard() }
        .sheet(item: $clearRequest) { request in
            ClipboardClearSheet(request: request, doors: clearDoors)
        }
    }

    private func inert(_ key: SettingKey) -> Bool {
        ClipboardHistoryGates(
            isOn: model.core.isClipboardOn,
            problem: model.clipboard.problem
        ).inertReason(for: key) != nil
    }

    private var settings: ClipboardSettings { model.core.clipboardSettings }

    @ViewBuilder private func row(_ key: SettingKey) -> some View {
        let controls = SettingsCatalog.kiwiHub
        switch key {
        case .clipboard(.removeAfter):
            menu(
                controls.removeAfter,
                key: key,
                help: ClipboardHistoryWords.removeAfterHelp,
                options: ClipboardSettings.RemoveAfter.allCases,
                value: settings.removeAfter,
                title: ClipboardHistoryWords.step
            ) { .removeAfter($0) }
        case .clipboard(.historyLimit):
            menu(
                controls.historyLimit,
                key: key,
                help: ClipboardHistoryWords.historyLimitHelp,
                options: ClipboardSizes.options(
                    ClipboardSizes.historySteps,
                    holding: settings.historyLimit
                ),
                value: settings.historyLimit,
                title: ClipboardSizes.megabytes
            ) { .historyLimit($0) }
        case .clipboard(.skipLargerThan):
            menu(
                controls.skipLarger,
                key: key,
                help: ClipboardHistoryWords.skipLargerHelp,
                options: ClipboardSizes.options(
                    ClipboardSizes.skipSteps,
                    holding: settings.skipLargerThan
                ),
                value: settings.skipLargerThan,
                title: ClipboardSizes.megabytes
            ) { .skipLargerThan($0) }
        case .clipboard(.recordRemoteCopies):
            otherDevices(inert: inert(key))
        case .clipboard(.clear):
            stored(inert: inert(key))
        default:
            let _ = assertionFailure("unrendered census key: \(key.id)")
            EmptyView()
        }
    }

    /// The menu shows what holds, so a pick that waits for its
    /// question leaves the old value standing.
    private func menu<Value: Hashable>(
        _ control: SettingsControl,
        key: SettingKey,
        help: String,
        options: [Value],
        value: Value,
        title: @escaping @MainActor (Value) -> String,
        change: @escaping (Value) -> ClipboardSettingChange
    ) -> some View {
        DropdownRow(
            label: control.text,
            spokenValue: title(value),
            help: help
        ) {
            Picker(
                "",
                selection: Binding(
                    get: { value },
                    set: { picked in
                        guard picked != value else { return }
                        model.pickClipboard(change(picked))
                    }
                )
            ) {
                ForEach(options, id: \.self) { Text(title($0)).tag($0) }
            }
            .disabled(inert(key))
        }
        .searchAnchored(control)
    }

    private func otherDevices(inert: Bool) -> some View {
        let isOn = settings.recordsRemoteCopies
        return VStack(alignment: .leading, spacing: 4) {
            ToggleRow(
                label: SettingsCatalog.kiwiHub.otherDevices.text,
                isOn: Binding(
                    get: { isOn },
                    set: { model.pickClipboard(.recordsRemoteCopies($0)) }
                ),
                help: ClipboardHistoryWords.otherDevicesHelp,
                disabled: inert
            )
            if isOn {
                Text(ClipboardHistoryWords.otherDevicesCaption)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, ToggleRow.captionIndent)
            }
        }
        .searchAnchored(SettingsCatalog.kiwiHub.otherDevices)
    }

    private func stored(inert: Bool) -> some View {
        let stored = model.clipboard.stored
        var holdsAny = false
        if case .holds(let tally) = stored { holdsAny = tally.count > 0 }
        return SettingsActionRow(
            title: ClipboardHistoryWords.storedRow,
            caption: inert ? nil : ClipboardHistoryWords.stored(stored)
        ) {
            Button(SettingsCatalog.kiwiHub.clearHistory.text) {
                Task { clearRequest = await model.clipboardClearRequest() }
            }
            .settingsActionButton()
            .disabled(inert || !holdsAny)
        }
        .searchAnchored(SettingsCatalog.kiwiHub.clearHistory)
    }

    private var clearDoors: ClipboardClearDoors {
        let core = model.core
        return ClipboardClearDoors(
            scope: { core.clipboardClearScope($0) },
            tally: {
                await core.tallyClipboard($0, includingFavorites: $1)
            },
            clear: {
                await core.clearClipboard($0, includingFavorites: $1)
            }
        )
    }
}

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
        if let failure = model.clipboard.failure,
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
            return Line(text: ClipboardHistoryWords.newer)
        }
        if state.problem != nil {
            // Recording goes on by the settings it started with.
            return recording == .unavailable
                ? Line(
                    text: ClipboardText.unavailable(.settings),
                    acts: [.retry, .useDefaults]
                )
                : Line(
                    text: ClipboardHistoryWords.damaged,
                    acts: [.saveAgain]
                )
        }
        switch recording {
        case .stopped: return Line(text: ClipboardHistoryWords.stopped)
        case .unavailable:
            return state.reason.map {
                Line(
                    text: ClipboardText.unavailable($0),
                    acts: ClipboardText.retries($0) ? [.retry] : []
                )
            }
        case .readsDenied, .favoritesFillLimit:
            return ClipboardText.warning(recording, pastes: true)
                .map { Line(text: $0) }
        case .off, .opening, .recording: return nil
        }
    }
}
