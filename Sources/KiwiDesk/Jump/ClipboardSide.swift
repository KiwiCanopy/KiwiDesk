import AppKit
import KiwiDeskCore

/// The Clipboard side while it is open (#4167). It goes with the
/// side, and every copied text in it.
struct ClipboardSide {
    enum Content {
        /// Core has not answered yet; drawn as nothing.
        case loading
        case list(ClipboardListState)
        case unavailable(ClipboardReading.Reason)
    }

    /// What the footer says in place of the hints, until the next
    /// key or click.
    enum Notice: Equatable {
        case deleted
        case gone
        case pickFailed
        /// No longer a favorite, and older than items are kept.
        case expiring
    }

    /// How far the rows on screen answer the query.
    enum Answer {
        /// They are still the last query's.
        case awaited
        /// The start of it, while the search goes on.
        case partial
        /// All of it, or no query; a change to the history is searched
        /// again under it.
        case whole
    }

    /// This opening of the side; an answer to another one is late.
    let opening = UUID()
    var content = Content.loading {
        didSet { if list == nil { isEmptyKnown = false } }
    }
    /// The app a paste goes to: the one in front as the side opened.
    let target: ClipboardPasteTarget?
    var recording: ClipboardRecordingState
    /// Whether KiwiDesk may press ⌘V.
    var pastes: Bool
    var query = ""
    var filters = ClipboardFilters()
    var answer = Answer.whole {
        didSet {
            guard answer != .awaited else { return }
            isEmptyKnown = answer == .whole && list != nil
        }
    }
    /// Whether an empty list may say so: what is on screen, the last
    /// query's while this one's is awaited, was a whole answer.
    private(set) var isEmptyKnown = false
    /// Counts the searches, so a late answer to an older one is told.
    var searches = 0
    /// ↩ pressed ahead of the rows it was meant for.
    var waitingPick: ClipboardPress?
    /// A pick is being written; a second one would write over it.
    var isPicking = false
    var notice: Notice?
    /// Whether ⌘Z brings a deleted item back: until something is
    /// typed, when it is the field's again.
    var undoes = false
    /// By bundle ID, as the user reads them.
    var appNames: [String: String] = [:]
    /// By item, read as its row first shows.
    var thumbnails: [UUID: NSImage] = [:]
    var askedThumbnails: Set<UUID> = []
    /// The item the next read selects: one just brought back.
    var selecting: UUID?

    var list: ClipboardListState? {
        get {
            if case .list(let list) = content { return list }
            return nil
        }
        set { if let newValue { content = .list(newValue) } }
    }

    /// Such a query finds nothing and hides nothing.
    var isQueryBlank: Bool { query.allSatisfy(\.isWhitespace) }

    /// The rows for what was typed are still on their way.
    var isWaiting: Bool {
        switch answer {
        case .awaited: return true
        // The chips hide what is found so far; more may come.
        case .partial: return list?.rows.isEmpty != false
        case .whole:
            if case .loading = content { return true }
            return false
        }
    }

    /// Whether "Try Again" is offered: the reasons an act of the
    /// user may end.
    var retries: Bool {
        switch content {
        case .unavailable(.key), .unavailable(.files): true
        default: false
        }
    }
}

/// What the side asks of Core and of the controller.
struct ClipboardDoors {
    var enter: @MainActor () -> ClipboardPasteTarget? = { nil }
    var leave: @MainActor () -> Void = {}
    var read: @MainActor () async -> ClipboardReading = {
        .unavailable(.notOpen)
    }
    var recording: @MainActor () -> ClipboardRecordingState = { .off }
    var pastes: @MainActor () -> Bool = { true }
    var search:
        @MainActor (
            String, [String: String],
            @escaping @MainActor @Sendable ([ClipboardMatch]) -> Void
        ) async -> [ClipboardMatch]? = { _, _, _ in nil }
    var thumbnail: @MainActor (UUID) async -> NSImage? = { _ in nil }
    var appName: @MainActor (String) -> String? = { _ in nil }
    /// How long a close keeps the panel for a double click's second
    /// press (#3209); asked at the press.
    var clickHold: @MainActor () -> TimeInterval = { 0 }
    /// Writes the item, then closes KiwiHub, held that long, and
    /// pastes; answers only what keeps KiwiHub open.
    var pick:
        @MainActor (UUID, ClipboardPress, TimeInterval) async
            -> ClipboardSide.Notice? = { _, _, _ in nil }
    var setFavorite: @MainActor (UUID, Bool) async -> Bool = { _, _ in
        false
    }
    var isPastLimit: @MainActor (ClipboardItem) -> Bool = { _ in false }
    var delete: @MainActor (UUID) async -> Bool = { _ in false }
    var undo: @MainActor () async -> ClipboardUndoOutcome = {
        .nothingToUndo
    }
    var retry: @MainActor () async -> Void = {}
    var now: @MainActor () -> Date = { Date() }
    /// Whose days the list's headings are.
    var calendar: @MainActor () -> Calendar = { .current }
}
