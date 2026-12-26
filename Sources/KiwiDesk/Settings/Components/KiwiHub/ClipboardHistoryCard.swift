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
        .sheet(item: $clearRequest) { request in
            ClipboardClearSheet(
                request: request,
                doors: model.clipboardClearDoors,
                look: model.clipboard.look
            )
        }
    }

    private func inert(_ key: SettingKey) -> Bool {
        ClipboardHistoryGates(
            isOn: model.core.isClipboardOn,
            problem: model.clipboard.problem,
            knowsSettings: model.clipboard.knowsSettings
        ).inertReason(for: key) != nil
    }

    private var settings: ClipboardSettings { model.core.clipboardSettings }

    /// The file has not read in this run, so the values are not the
    /// user's: draw none.
    private var isUnknown: Bool { !model.clipboard.knowsSettings }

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
        let isUnknown = isUnknown
        let options = isUnknown ? [value] : options
        let title = { isUnknown ? ClipboardHistoryWords.unset : title($0) }
        return VStack(alignment: .leading, spacing: 4) {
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
            luaNote(change(value))
        }
        .searchAnchored(control)
    }

    /// Drawn while a choice here would not outlast `init.lua`'s next
    /// load.
    @ViewBuilder private func luaNote(
        _ change: ClipboardSettingChange
    ) -> some View {
        if model.core.luaSetsClipboard(change) {
            note(ClipboardHistoryWords.luaSets(deletes: change.mayDelete))
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(SettingsTheme.ink3)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func otherDevices(inert: Bool) -> some View {
        let isOn = settings.recordsRemoteCopies && !isUnknown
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
                note(ClipboardHistoryWords.otherDevicesCaption)
                    .padding(.leading, ToggleRow.captionIndent)
            }
            luaNote(.recordsRemoteCopies(isOn))
                .padding(.leading, ToggleRow.captionIndent)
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
}
