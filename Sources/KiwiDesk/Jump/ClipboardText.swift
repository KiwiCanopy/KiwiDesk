import Foundation
import KiwiDeskCore

/// What the Clipboard side says (#4167).
@MainActor
enum ClipboardText {
    static func heading(_ group: ClipboardGroup) -> String {
        switch group {
        case .favorites: L("clipboard.group.favorites", "Favorites")
        case .today: L("clipboard.group.today", "Today")
        case .yesterday: L("clipboard.group.yesterday", "Yesterday")
        case .earlier: L("clipboard.group.earlier", "Earlier")
        }
    }

    static func kind(_ kind: ClipboardKind) -> String {
        switch kind {
        case .text: L("clipboard.filter.text", "Text")
        case .image: L("clipboard.filter.images", "Images")
        case .files: L("clipboard.filter.files", "Files")
        }
    }

    static func span(_ span: ClipboardSpan) -> String {
        switch span {
        case .anyTime: L("clipboard.span.any", "Any Time")
        case .today: heading(.today)
        case .yesterday: heading(.yesterday)
        case .last7Days: L("clipboard.span.week", "Last 7 Days")
        case .last30Days: L("clipboard.span.month", "Last 30 Days")
        case .lastYear: L("clipboard.span.year", "Last 12 Months")
        }
    }

    /// nil is any type.
    static func fileType(_ type: ClipboardFileType?) -> String {
        switch type {
        case nil: L("clipboard.type.any", "Any Type")
        case .documents: L("clipboard.type.documents", "Documents")
        case .pdf: L("clipboard.type.pdf", "PDF")
        case .audio: L("clipboard.type.audio", "Audio")
        case .video: L("clipboard.type.video", "Video")
        case .archives: L("clipboard.type.archives", "Archives")
        case .folders: L("clipboard.type.folders", "Folders")
        case .other: L("clipboard.type.other", "Other")
        }
    }

    static var fileTypeName: String { L("clipboard.type.label", "File type") }
    static var filterName: String { L("clipboard.filter.label", "Filter") }
    static var spanName: String { L("clipboard.span.label", "Date") }

    /// The chips after a step: what now shows.
    static func spoken(_ filters: ClipboardFilters) -> String {
        let kinds = ClipboardKind.allCases.filter(filters.kinds.contains)
        let shown =
            kinds.isEmpty
            ? L("clipboard.filter.all", "All")
            : LocalizedList.join(kinds.map(kind))
        return [shown, filters.fileType.map(fileType), span(filters.span)]
            .compactMap { $0 }.joined(separator: ", ")
    }

    // MARK: Rows

    static var image: String { L("clipboard.row.image", "Image") }
    static var blank: String { L("clipboard.row.blank", "Blank text") }

    /// Several files by one of their names.
    static func files(_ name: String, more: Int) -> String {
        L("clipboard.row.files", "%1$@ and %2$d more", name, more)
    }

    // MARK: Instead of the list

    static func emptyList(_ list: ClipboardListState) -> String {
        list.items.isEmpty
            ? L(
                "clipboard.empty",
                "Nothing copied yet. What you copy will show up here."
            )
            : L(
                "clipboard.no_match",
                "Nothing matches. Press Esc to show everything."
            )
    }

    static func unavailable(_ reason: ClipboardReading.Reason) -> String {
        switch reason {
        case .notOpen: ""
        case .key:
            L(
                "clipboard.unavailable.key",
                "KiwiDesk can't open the clipboard history. Your keychain "
                    + "may be locked. Nothing was deleted."
            )
        case .newerFormat:
            L(
                "clipboard.unavailable.newer",
                "This history is from a newer KiwiDesk. Update KiwiDesk to "
                    + "open it."
            )
        case .files:
            L(
                "clipboard.unavailable.files",
                "KiwiDesk can't read the clipboard history right now. "
                    + "Nothing was deleted."
            )
        case .settings:
            L(
                "clipboard.unavailable.settings",
                "KiwiDesk can't read the clipboard settings, so it isn't "
                    + "keeping new copies."
            )
        case .config:
            L(
                "clipboard.unavailable.config",
                "Your init.lua has a problem, so KiwiDesk isn't keeping new "
                    + "copies. Nothing was deleted."
            )
        }
    }

    /// Whether "Try Again" is offered: the reasons an act of the user
    /// may end. `.settings` waits for the KiwiHub page's own choices.
    nonisolated static func retries(_ reason: ClipboardReading.Reason) -> Bool
    {
        reason == .key || reason == .files
    }

    static var tryAgain: String { L("clipboard.try_again", "Try Again") }

    /// The line above the list: why copies are not kept, else why ↩
    /// only copies.
    static func warning(
        _ recording: ClipboardRecordingState,
        pastes: Bool
    ) -> String? {
        switch recording {
        case .readsDenied:
            return L(
                "clipboard.warning.reads_denied",
                "macOS doesn't let KiwiDesk read the clipboard, so new "
                    + "copies aren't kept. Allow it in Privacy & Security ▸ "
                    + "Paste from Other Apps."
            )
        case .favoritesFillLimit:
            return L(
                "clipboard.warning.favorites_full",
                "Your favorites fill the history limit, so new copies "
                    + "aren't kept. Unfavorite an item or raise the limit."
            )
        case .off, .stopped, .opening, .unavailable, .recording:
            return pastes
                ? nil
                : L(
                    "clipboard.warning.accessibility",
                    "KiwiDesk needs Accessibility to paste. %1$@ copies "
                        + "instead.",
                    "↩"
                )
        }
    }

    // MARK: Notices

    static func notice(_ notice: ClipboardSide.Notice) -> String {
        switch notice {
        case .deleted:
            L(
                "clipboard.notice.deleted",
                "Deleted. %1$@ brings it back.",
                "⌘Z"
            )
        case .gone:
            L(
                "clipboard.notice.gone",
                "That item is no longer in the history."
            )
        case .pickFailed:
            L("clipboard.notice.failed", "KiwiDesk couldn't copy that item.")
        case .expiring:
            L(
                "clipboard.notice.expiring",
                "No longer a favorite. It's past your time limit and will be "
                    + "removed soon. %1$@ keeps it.",
                "⌘D"
            )
        }
    }

    static func favored(_ favorite: Bool) -> String {
        favorite
            ? L("clipboard.spoken.favored", "Added to favorites")
            : L("clipboard.spoken.unfavored", "Removed from favorites")
    }

    static var restored: String {
        L("clipboard.spoken.restored", "Brought back")
    }

    /// After KiwiHub closed on a paste that only copied.
    static var copied: String {
        L(
            "clipboard.spoken.copied",
            "Copied. Press %1$@ to paste.",
            "⌘V"
        )
    }

    // MARK: VoiceOver's actions

    static var actPlain: String {
        L("clipboard.action.paste_plain", "Paste as Plain Text")
    }
    static var actCopy: String { L("clipboard.action.copy", "Copy") }
    static var actDelete: String { L("clipboard.action.delete", "Delete") }

    static func actFavorite(_ isFavorite: Bool) -> String {
        isFavorite
            ? L("clipboard.action.unfavorite", "Remove from Favorites")
            : L("clipboard.action.favorite", "Add to Favorites")
    }
}
