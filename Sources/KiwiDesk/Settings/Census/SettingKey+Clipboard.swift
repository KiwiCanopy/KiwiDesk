/// The clipboard history's rows on the KiwiHub page (#4167): this
/// Mac's own `clipboard/settings.json`, written at once and never in
/// the draft. The switch is the Clipboard row of `kiwiHubSides`.
enum ClipboardHistoryKey: String, CaseIterable, Hashable {
    case removeAfter = "clipboard.remove_after"
    case historyLimit = "clipboard.history_limit"
    case skipLargerThan = "clipboard.skip_larger_than"
    case recordRemoteCopies = "clipboard.record_remote_copies"
    case clear = "clipboard.clear_history"
    /// Lua and the command line only, as `kiwihub.set_key` is.
    case mergeWithin = "clipboard.merge_within"
    case skipApps = "clipboard.skip_apps"
}

extension ClipboardHistoryKey {
    var placement: SettingPlacement {
        switch self {
        case .removeAfter, .historyLimit, .skipLargerThan,
            .recordRemoteCopies:
            return .row(
                .kiwiHub,
                .clipboardHistory,
                .atRest,
                gate: .runtimeAnyOf([
                    .clipboardOff, .clipboardSettingsUnreadable,
                ])
            )
        case .clear:
            // A clear needs the history, not its settings.
            return .row(
                .kiwiHub,
                .clipboardHistory,
                .atRest,
                gate: .runtime(.clipboardOff)
            )
        case .mergeWithin, .skipApps:
            return .luaOnly
        }
    }

    var text: SettingRowText {
        switch self {
        case .removeAfter:
            return .text(
                "clipboard.settings.remove_after",
                help: "clipboard.settings.remove_after.help"
            )
        case .historyLimit:
            return .text(
                "clipboard.settings.history_limit",
                help: "clipboard.settings.history_limit.help"
            )
        case .skipLargerThan:
            return .text(
                "clipboard.settings.skip_larger",
                help: "clipboard.settings.skip_larger.help"
            )
        case .recordRemoteCopies:
            return .text(
                "clipboard.settings.other_devices",
                caption: "clipboard.settings.other_devices.caption",
                help: "clipboard.settings.other_devices.help"
            )
        case .clear:
            return .text("clipboard.settings.clear")
        case .mergeWithin, .skipApps:
            return .none
        }
    }
}
