import Foundation

/// Where a search found an item (#4167 ▸ The side).
public struct ClipboardMatch: Equatable, Sendable {
    public enum Place: Equatable, Sendable {
        /// `text` is the item's text around the match.
        case text
        /// The name of its file at this place in `files`.
        case file(Int)
        /// The name of the app it was copied from.
        case app
    }

    public let id: UUID
    public let place: Place
    /// One line to show, and what matched in it.
    public let text: String
    public let range: Range<String.Index>
}

/// Searches the history, off the main actor (#4167). It keeps the
/// texts it opened for the next letter typed, up to `budget`, and
/// `drop` lets them all go: no copied text outlives KiwiHub's side
/// in memory.
actor ClipboardSearch {
    /// Bytes of text kept open; any more is opened for each search.
    let budget: Int
    /// How long a search runs before it hands over a part, and
    /// between two.
    let partsAfter: Duration
    /// Bytes asked of the store at once, so a copy waits no longer.
    private static let batch = 4_000_000
    private static let batchItems = 256

    private var texts: [UUID: String] = [:]
    private var held = 0
    /// The last session that ended: a search of it, however late it
    /// gets here, keeps nothing.
    private var ended = 0

    init(
        budget: Int = 64_000_000,
        partsAfter: Duration = .milliseconds(200)
    ) {
        self.budget = budget
        self.partsAfter = partsAfter
    }

    var heldBytes: Int { held }

    /// Lets every text go and keeps none for `session` or one before.
    func drop(through session: Int) {
        texts = [:]
        held = 0
        ended = max(ended, session)
    }

    /// The items `query` finds, as the list draws them: favorites
    /// first, newest first in each. `appNames` are by bundle ID, as
    /// the user reads them; a blank query finds nothing. Where it
    /// takes longer than `partsAfter`, `onPart` gets what is found so
    /// far, the start of the answer. Throws where it was cancelled or
    /// the store closed.
    func matches(
        _ query: String,
        in items: [ClipboardItem],
        appNames: [String: String],
        store: ClipboardStore,
        session: Int,
        onPart: @Sendable ([ClipboardMatch]) async -> Void = { _ in }
    ) async throws -> [ClipboardMatch] {
        guard query.contains(where: { !$0.isWhitespace }) else { return [] }
        forget(allBut: items)
        let ordered =
            items.filter(\.isFavorite) + items.filter { !$0.isFavorite }
        let finder = ClipboardTextSearch(query)
        let clock = ContinuousClock()
        var told = clock.now
        var isNew = false
        var found: [ClipboardMatch] = []
        // Opened for the items just ahead, some not to be held.
        var ahead: [UUID: String?] = [:]
        for (place, item) in ordered.enumerated() {
            // A letter typed since makes this search worthless.
            try Task.checkCancellation()
            var match = Self.quickMatch(query, item)
            if match == nil, item.kind == .text {
                if texts[item.id] == nil, ahead[item.id] == nil {
                    ahead = try await open(
                        from: ordered[place...],
                        past: query,
                        store: store,
                        session: session
                    )
                }
                if let text = texts[item.id] ?? ahead[item.id] ?? nil {
                    match = try Self.textMatch(finder, item.id, text)
                }
            }
            if let match = match ?? Self.appMatch(query, item, appNames) {
                found.append(match)
                isNew = true
            }
            if isNew, clock.now - told >= partsAfter {
                await onPart(found)
                (told, isNew) = (clock.now, false)
            }
        }
        try Task.checkCancellation()
        return found
    }

    /// The next texts to search, one batch: those not held whose list
    /// line does not match already.
    private func open(
        from items: ArraySlice<ClipboardItem>,
        past query: String,
        store: ClipboardStore,
        session: Int
    ) async throws -> [UUID: String?] {
        // No batch is longer, and the quick look at each is not free.
        var wanted: [UUID] = []
        for item in items where item.kind == .text && texts[item.id] == nil {
            if wanted.count == Self.batchItems { break }
            if Self.quickMatch(query, item) == nil { wanted.append(item.id) }
        }
        let opened = try await store.texts(of: wanted[...], upTo: Self.batch)
        for (id, text) in zip(wanted, opened) {
            if let text, session > ended { hold(text, of: id) }
        }
        return Dictionary(zip(wanted, opened)) { first, _ in first }
    }

    private func hold(_ text: String, of id: UUID) {
        let size = text.utf8.count
        guard texts[id] == nil, held + size <= budget else { return }
        texts[id] = text
        held += size
    }

    /// Lets go of what left the history.
    private func forget(allBut items: [ClipboardItem]) {
        guard !texts.isEmpty else { return }
        let kept = Set(items.map(\.id))
        for (id, text) in texts where !kept.contains(id) {
            texts[id] = nil
            held -= text.utf8.count
        }
    }

    // MARK: Matching

    /// A match the list itself shows, with nothing to open.
    private static func quickMatch(
        _ query: String,
        _ item: ClipboardItem
    ) -> ClipboardMatch? {
        if let line = item.preview, let range = range(of: query, in: line) {
            return ClipboardMatch(
                id: item.id,
                place: .text,
                text: line,
                range: range
            )
        }
        for (place, file) in item.files.enumerated() {
            let name = file.lastPathComponent
            guard let range = range(of: query, in: name) else { continue }
            return ClipboardMatch(
                id: item.id,
                place: .file(place),
                text: name,
                range: range
            )
        }
        return nil
    }

    private static func appMatch(
        _ query: String,
        _ item: ClipboardItem,
        _ names: [String: String]
    ) -> ClipboardMatch? {
        guard let name = item.sourceApp.flatMap({ names[$0] }),
            let range = range(of: query, in: name)
        else { return nil }
        return ClipboardMatch(
            id: item.id,
            place: .app,
            text: name,
            range: range
        )
    }

    private static func textMatch(
        _ finder: ClipboardTextSearch,
        _ id: UUID,
        _ text: String
    ) throws -> ClipboardMatch? {
        guard let range = try finder.firstMatch(in: text) else { return nil }
        let excerpt = excerpt(of: text, around: range)
        return ClipboardMatch(
            id: id,
            place: .text,
            text: excerpt.text,
            range: excerpt.range
        )
    }

    private static func range(
        of query: String,
        in text: String
    ) -> Range<String.Index>? {
        JumpSearch.nameMatch(query, in: text)?.range
    }

    /// Characters shown ahead of a match, so it is not cut off.
    private static let lead = 24

    /// The match on one line with some of what is around it, white
    /// space single, as the preview is.
    static func excerpt(
        of text: String,
        around match: Range<String.Index>
    ) -> (text: String, range: Range<String.Index>) {
        let before = text[..<match.lowerBound]
        let start = before.suffix(lead)
        let ahead =
            (start.startIndex > text.startIndex ? "…" : "")
            + flat(start).drop { $0 == " " }
        let hit = flat(text[match].prefix(ClipboardCopy.previewLimit))
        let after = flat(
            text[match.upperBound...].prefix(ClipboardCopy.previewLimit)
        )
        let line = ahead + hit + after
        // Counted in UTF-8, since a mark that led `hit` joins the
        // character ahead of it; the range then takes both.
        let from = line.utf8.index(
            line.startIndex,
            offsetBy: ahead.utf8.count
        )
        let to = line.utf8.index(from, offsetBy: hit.utf8.count)
        return (line, line.rangeOfComposedCharacterSequences(for: from..<to))
    }

    /// Runs of white space as one space, at the ends too.
    private static func flat(_ text: Substring) -> String {
        var out = ""
        for character in text {
            if !character.isWhitespace {
                out.append(character)
            } else if out.last != " " {
                out.append(" ")
            }
        }
        return out
    }
}
