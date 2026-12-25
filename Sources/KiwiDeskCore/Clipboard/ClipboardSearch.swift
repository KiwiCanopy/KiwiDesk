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
    /// Bytes asked of the store at once, so a copy waits no longer.
    private static let batch = 4_000_000

    private var texts: [UUID: String] = [:]
    private var held = 0
    /// The last session that ended: a search of it, however late it
    /// gets here, keeps nothing.
    private var ended = 0

    init(budget: Int = 64_000_000) { self.budget = budget }

    var heldBytes: Int { held }

    /// Lets every text go and keeps none for `session` or one before.
    func drop(through session: Int) {
        texts = [:]
        held = 0
        ended = max(ended, session)
    }

    /// The items `query` finds, in their order. `appNames` are by
    /// bundle ID, as the user reads them; a blank query finds
    /// nothing. Throws where it was cancelled or the store closed.
    func matches(
        _ query: String,
        in items: [ClipboardItem],
        appNames: [String: String],
        store: ClipboardStore,
        session: Int
    ) async throws -> [ClipboardMatch] {
        guard query.contains(where: { !$0.isWhitespace }) else { return [] }
        var found: [UUID: ClipboardMatch] = [:]
        var unread: [UUID] = []
        forget(allBut: items)
        for item in items {
            // A letter typed since makes this search worthless.
            try Task.checkCancellation()
            if let match = Self.quickMatch(query, item) {
                found[item.id] = match
            } else if item.kind == .text {
                if let text = texts[item.id] {
                    found[item.id] = Self.textMatch(query, item.id, text)
                } else {
                    unread.append(item.id)
                }
            }
        }
        var rest = unread[...]
        while !rest.isEmpty {
            try Task.checkCancellation()
            let opened = try await store.texts(of: rest, upTo: Self.batch)
            for (id, text) in zip(rest, opened) {
                guard let text else { continue }
                found[id] = Self.textMatch(query, id, text)
                if session > ended { hold(text, of: id) }
            }
            rest = rest.dropFirst(opened.count)
        }
        try Task.checkCancellation()
        return items.compactMap {
            found[$0.id] ?? Self.appMatch(query, $0, appNames)
        }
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
        _ query: String,
        _ id: UUID,
        _ text: String
    ) -> ClipboardMatch? {
        guard let range = range(of: query, in: text) else { return nil }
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
