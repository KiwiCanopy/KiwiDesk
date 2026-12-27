import Foundation
import KiwiDeskCore

/// The Clipboard row's and the Clipboard history card's words
/// (#4167). A history that does not open says so as KiwiHub's side
/// does (`ClipboardText`).
@MainActor
enum ClipboardHistoryWords {
    // MARK: The row in Sides

    static var offNote: String {
        L(
            "clipboard.settings.off_note",
            "Keeps a history of what you copy, encrypted on this Mac."
        )
    }
    static var leftOver: String {
        L(
            "clipboard.settings.left_over",
            "%1$@ is off, but part of its history couldn't be "
                + "deleted. KiwiDesk tries again when it next starts.",
            KiwiHubSide.clipboard.title
        )
    }
    static var newer: String {
        L(
            "clipboard.settings.newer",
            "A newer KiwiDesk saved the clipboard settings. Update "
                + "KiwiDesk to change them."
        )
    }
    static var newerStopped: String {
        L(
            "clipboard.settings.newer_stopped",
            "A newer KiwiDesk saved the clipboard settings, so new copies "
                + "aren't kept. Update KiwiDesk to use them."
        )
    }
    /// Under a setting `init.lua` sets: a choice here is saved, and
    /// the next load puts `init.lua`'s value over it.
    static func luaSets(deletes: Bool) -> String {
        deletes
            ? L(
                "clipboard.settings.lua_sets_limit",
                "init.lua sets this too. When it loads again, its value "
                    + "returns and items it doesn't keep are deleted."
            )
            : L(
                "clipboard.settings.lua_sets",
                "init.lua sets this too. A change here lasts until it loads "
                    + "again."
            )
    }
    static var deleting: String {
        L(
            "clipboard.settings.deleting",
            "KiwiDesk is still deleting the history. Try again in a moment."
        )
    }

    static func failure(_ failure: ClipboardPageFailure) -> String {
        switch failure {
        case .turnOn:
            L(
                "clipboard.settings.failed.turn_on",
                "KiwiDesk couldn't turn on %1$@. Try again.",
                KiwiHubSide.clipboard.title
            )
        case .turnOff:
            L(
                "clipboard.settings.failed.turn_off",
                "KiwiDesk couldn't turn off %1$@. Nothing was deleted.",
                KiwiHubSide.clipboard.title
            )
        case .change, .defaults:
            L(
                "clipboard.settings.failed.change",
                "KiwiDesk couldn't save this, so nothing changed."
            )
        }
    }

    // MARK: The card

    static var caption: String {
        L(
            "clipboard.settings.caption",
            "Stays on this Mac and never syncs. Favorites are kept until "
                + "you delete them."
        )
    }
    static func reason(_ reason: ClipboardHistoryGates.InertReason)
        -> String
    {
        switch reason {
        case .off:
            L(
                "clipboard.settings.off_reason",
                "Turn on %1$@ to use these settings.",
                KiwiHubSide.clipboard.title
            )
        case .settingsUnreadable:
            L(
                "clipboard.settings.unreadable",
                "KiwiDesk can't read the clipboard settings, so they "
                    + "can't be changed."
            )
        }
    }
    static var stopped: String {
        L(
            "clipboard.settings.stopped",
            "KiwiDesk isn't managing windows right now, so new copies "
                + "aren't kept."
        )
    }
    static var damaged: String {
        L(
            "clipboard.settings.damaged",
            "KiwiDesk can't read the clipboard settings file, so the "
                + "settings can't be changed. It still uses the last ones."
        )
    }
    static var saveAgain: String {
        L("clipboard.settings.save_again", "Save Settings Again")
    }
    static var useDefaultsRow: String {
        L("clipboard.settings.use_defaults_row", "Use Default Settings…")
    }

    static var removeAfterHelp: String {
        L(
            "clipboard.settings.remove_after.help",
            "Counted from when you last copied an item. Favorites stay. "
                + "If a shorter time would remove items, Settings asks "
                + "first."
        )
    }
    static var historyLimitHelp: String {
        L(
            "clipboard.settings.history_limit.help",
            "When the history is full, the oldest items go first. "
                + "Favorites stay. If a smaller limit would remove items, "
                + "Settings asks first."
        )
    }
    static var skipLargerHelp: String {
        L(
            "clipboard.settings.skip_larger.help",
            "A larger copy still pastes as usual. It just isn't kept in "
                + "the history."
        )
    }
    static var otherDevicesCaption: String {
        L(
            "clipboard.settings.other_devices.caption",
            "A password copied on your iPhone can land in the history."
        )
    }
    static var otherDevicesHelp: String {
        L(
            "clipboard.settings.other_devices.help",
            "Copies from your iPhone, iPad or another Mac arrive through "
                + "Universal Clipboard. KiwiDesk can't see which app they "
                + "came from, so it skips a password only if the copy is "
                + "marked as one. Turning this off deletes nothing "
                + "already kept."
        )
    }

    static func step(_ step: ClipboardSettings.RemoveAfter) -> String {
        switch step {
        case .hour: L("clipboard.settings.keep.hour", "One Hour")
        case .day: L("clipboard.settings.keep.day", "One Day")
        case .week: L("clipboard.settings.keep.week", "One Week")
        case .month: L("clipboard.settings.keep.month", "One Month")
        case .year: L("clipboard.settings.keep.year", "One Year")
        }
    }
    static var noLimit: String {
        L("clipboard.settings.no_limit", "No Limit")
    }

    /// Where the user's value is not known.
    static var unset: String { L("diff.value.unset", "—") }

    static var storedRow: String {
        L("clipboard.settings.stored", "Stored now")
    }
    static func stored(_ stored: ClipboardPageState.Stored) -> String? {
        switch stored {
        case .unknown: nil
        case .unreadable:
            L(
                "clipboard.settings.stored.unreadable",
                "Can't be read right now"
            )
        case .holds(let tally) where tally.count == 0:
            L("clipboard.settings.stored.none", "No items")
        case .holds(let tally):
            L(
                "clipboard.settings.stored.items",
                "Items: %1$d (%2$@)",
                tally.count,
                ClipboardSizes.bytes(tally.bytes)
            )
        }
    }
}

/// Sizes as the card and its questions write them, in the units the
/// limits count: 1,000,000 bytes to a megabyte.
enum ClipboardSizes {
    static let historySteps = [250, 500, 1_000, 5_000, 0]
    static let skipSteps = [10, 50, 100, 0]

    /// `steps` with a value set between them, in size order; No Limit
    /// stays last.
    static func options(_ steps: [Int], holding value: Int) -> [Int] {
        guard !steps.contains(value) else { return steps }
        let sized = steps.filter { $0 != 0 } + [value]
        return sized.sorted() + [0]
    }

    @MainActor static func megabytes(_ value: Int) -> String {
        guard value > 0 else { return ClipboardHistoryWords.noLimit }
        let (bytes, overflow) = value.multipliedReportingOverflow(
            by: 1_000_000
        )
        // Exact: a value in between never rounds to a step's name.
        return written(
            overflow ? Int.max : bytes,
            in: value.isMultiple(of: 1_000) ? .gb : .mb
        )
    }

    @MainActor static func bytes(_ count: Int) -> String {
        written(count, in: .all)
    }

    /// In the app's language, never the Mac's, as `LocalizedList` is.
    @MainActor private static func written(
        _ bytes: Int,
        in units: ByteCountFormatStyle.Units
    ) -> String {
        Int64(bytes).formatted(
            ByteCountFormatStyle(
                style: .file,
                allowedUnits: units,
                locale: Locale(
                    identifier:
                        LocalizationManager.shared.effectiveLocale ?? "en"
                )
            )
        )
    }
}
