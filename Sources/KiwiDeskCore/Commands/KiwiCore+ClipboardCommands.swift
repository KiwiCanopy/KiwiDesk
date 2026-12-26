import Foundation

/// The clipboard history's verbs (#4167): what the Settings card
/// does, from the command line, a shortcut or an event. A setter is
/// saved there, and holds for the session alone while `init.lua`
/// loads. No answer names an item, a count, a size or a date.
extension KiwiCore {
    func clipboardCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "clipboard.current":
            return .ok(clipboardCurrent())
        case "clipboard.switch_history":
            return clipboardAct(command) {
                guard let on = args.first?.boolValue else {
                    return .fail("expected boolean")
                }
                return switchClipboard(on)
            }
        case "clipboard.clear_history":
            return clipboardAct(command) { clearClipboard(args) }
        case "clipboard.use_default_settings":
            return clipboardAct(command) {
                answer { () throws(ClipboardSettingsFailure) in
                    try turnOnClipboardWithDefaults()
                }
            }
        case "clipboard.retry":
            return clipboardAct(command) {
                guard isClipboardOn else {
                    return .fail(clipboardMessage(.off))
                }
                retryClipboard()
                return .ok(clipboardCurrent())
            }
        case "clipboard.set_remove_after":
            guard let raw = args.first?.stringValue,
                let time = ClipboardSettings.RemoveAfter(rawValue: raw)
            else { return .expected(ClipboardSettings.RemoveAfter.self) }
            return setClipboard(.removeAfter(time))
        case "clipboard.set_history_limit":
            guard let limit = wholeNumber(args) else {
                return .fail("expected whole megabytes, 0 for no limit")
            }
            return setClipboard(.historyLimit(limit))
        case "clipboard.set_skip_larger_than":
            guard let limit = wholeNumber(args) else {
                return .fail("expected whole megabytes, 0 for any size")
            }
            return setClipboard(.skipLargerThan(limit))
        case "clipboard.set_merge_within":
            guard let seconds = wholeNumber(args) else {
                return .fail("expected whole seconds, 0 for no merging")
            }
            return setClipboard(.mergeWithin(TimeInterval(seconds)))
        case "clipboard.set_skip_apps":
            return setClipboardSkipApps(args)
        case "clipboard.set_record_remote_copies":
            guard let on = args.first?.boolValue else {
                return .fail("expected boolean")
            }
            return setClipboard(.recordsRemoteCopies(on))
        default:
            return .fail("unknown command: \(command)")
        }
    }

    // MARK: Settings

    /// Asked of the whole reload: a callback it sends an event to runs
    /// after the recorder's own load and would be saved.
    private func setClipboard(
        _ change: ClipboardSettingChange
    ) -> CommandResponse {
        guard !clipboard.isReloading else {
            clipboard.override(change)
            return .ok()
        }
        do {
            try changeClipboard(change)
            guard luaSetsClipboard(change) else { return .ok() }
            return .ok(
                .string(
                    "saved; init.lua sets this too, so its value returns "
                        + "at the next load"
                        + (change.mayDelete
                            ? " and what it does not keep is deleted" : "")
                )
            )
        } catch {
            return .fail(clipboardMessage(error))
        }
    }

    /// One list, as a Lua table or JSON; else one argument per app.
    private func setClipboardSkipApps(
        _ args: [JSONValue]
    ) -> CommandResponse {
        var values = args
        if args.count == 1, let list = args[0].arrayValue { values = list }
        let apps = values.compactMap(\.stringValue)
        guard apps.count == values.count else {
            return .fail("expected app names")
        }
        return setClipboard(
            .skipApps(AppWideSettings.neverDimmedEntries(apps))
        )
    }

    private func wholeNumber(_ args: [JSONValue]) -> Int? {
        guard let raw = args.first?.numberValue,
            let whole = Int(exactly: raw), whole >= 0
        else { return nil }
        return whole
    }

    // MARK: Acts

    /// Refused while the config loads: `init.lua` runs at every start
    /// and reload, and a synced one on every Mac, so the act would
    /// delete, or start recording, again and again.
    private func clipboardAct(
        _ command: String,
        _ act: () -> CommandResponse
    ) -> CommandResponse {
        guard !clipboard.isReloading else {
            return .fail(
                "\(command) never runs while the config loads, since "
                    + "init.lua runs at every start and reload; use "
                    + "Settings, a shortcut, an event or the command line"
            )
        }
        return act()
    }

    private func answer(
        _ act: () throws(ClipboardSettingsFailure) -> Void
    ) -> CommandResponse {
        do {
            try act()
            return .ok(clipboardCurrent())
        } catch {
            return .fail(clipboardMessage(error))
        }
    }

    private func switchClipboard(_ on: Bool) -> CommandResponse {
        answer { () throws(ClipboardSettingsFailure) in
            if on {
                try turnOnClipboard()
            } else {
                try turnOffClipboard()
            }
        }
    }

    private func clearClipboard(_ args: [JSONValue]) -> CommandResponse {
        guard let raw = args.first?.stringValue,
            let span = ClipboardClearSpan(rawValue: raw)
        else { return .expected(ClipboardClearSpan.self) }
        let rest = Array(args.dropFirst())
        var favorites = false
        if let given = rest.first, given != .null {
            guard let value = given.boolValue else {
                return .fail("expected boolean for include_favorites")
            }
            favorites = value
        }
        let days = rest.dropFirst().filter { $0 != .null }
        guard
            let range = span.range(days: days.map { $0.stringValue ?? "" })
        else {
            return .fail(
                span == .custom
                    ? "expected two days as YYYY-MM-DD"
                    : "only custom takes days"
            )
        }
        guard isClipboardOn else {
            return .fail(clipboardMessage(.off))
        }
        guard clipboard.mayClear else {
            return .fail(
                "the clipboard history is not open; clipboard.current "
                    + "says why"
            )
        }
        clipboard.startClear(
            clipboardClearScope(range),
            includingFavorites: favorites
        )
        return .ok(clipboardCurrent())
    }

    // MARK: Reading

    /// Whether it records, why not, and the settings in force, null
    /// where they were never read. Nothing here may tell what was
    /// copied, how much or when (`ClipboardCommandTests` ▸
    /// `currentKeys`).
    func clipboardCurrent() -> JSONValue {
        let (state, reason) = clipboardState
        return .object([
            "state": .string(state),
            "reason": reason.map(JSONValue.string) ?? .null,
            "last_clear": clipboard.lastClear
                .map { .string($0.rawValue) } ?? .null,
            "settings": knowsClipboardSettings
                ? Self.json(clipboardSettings) : .null,
        ])
    }

    /// Keyed as the setters are (`ClipboardCommandTests` ▸ `saves`).
    private static func json(_ settings: ClipboardSettings) -> JSONValue {
        .object([
            "remove_after": .string(settings.removeAfter.rawValue),
            "history_limit": .number(Double(settings.historyLimit)),
            "skip_larger_than": .number(Double(settings.skipLargerThan)),
            "merge_within": .number(settings.mergeWithin),
            "skip_apps": .array(settings.skipApps.map(JSONValue.string)),
            "record_remote_copies": .bool(settings.recordsRemoteCopies),
        ])
    }

    private var clipboardState: (state: String, reason: String?) {
        if isDeletingClipboard { return ("deleting", nil) }
        switch clipboardRecording {
        case .off: return (owesClipboardDelete ? "delete_owed" : "off", nil)
        case .stopped: return ("stopped", nil)
        case .opening: return ("opening", nil)
        case .recording:
            // Still open over settings that broke since.
            return (
                "recording",
                clipboardSettingsProblem == nil ? nil : "settings"
            )
        case .favoritesFillLimit: return ("recording", "favorites_fill_limit")
        case .readsDenied: return ("unavailable", "reads_denied")
        case .unavailable:
            let reason: String? =
                switch clipboardUnavailableReason {
                case nil, .notOpen: nil
                case .key: "key"
                case .newerFormat: "newer_format"
                case .files: "files"
                case .settings: "settings"
                case .config: "config"
                }
            return ("unavailable", reason)
        }
    }
}

extension KiwiCore {
    /// The command line's English; the Settings card words its own.
    private func clipboardMessage(
        _ failure: ClipboardSettingsFailure
    ) -> String {
        switch failure {
        case .newerFormat:
            "a newer KiwiDesk wrote the clipboard settings; update KiwiDesk"
        case .unreadable where clipboardRecording == .unavailable:
            "the clipboard settings can't be read; clipboard.retry reads "
                + "them again, clipboard.use_default_settings replaces them"
        case .unreadable:
            "the clipboard settings can't be read; "
                + "clipboard.use_default_settings writes back the ones in "
                + "force"
        case .notWritten:
            "the clipboard settings were not saved; the disk may be full"
        case .notNeeded:
            "the clipboard settings can be read, or no history is there "
                + "to keep; clipboard.retry opens one that waits"
        case .off:
            "the clipboard history is off; clipboard.switch_history turns "
                + "it on"
        case .deleting:
            "the clipboard history is still being deleted"
        case .deleteOwed:
            "the last clipboard history is not fully deleted; "
                + "clipboard.switch_history false tries again"
        }
    }
}
