import KiwiDeskCore

/// The rows the filter holds on the page. Matches are worked out
/// afresh when the text, the layer or the part changes; after that a
/// row may join and never leaves, so one being recorded, cleared or
/// added stays under the hand working on it (#4152). A reload brings
/// in no row, whichever ids it keeps. Not observed: the
/// section's own body reads and advances it, and asking twice answers
/// the same.
@MainActor
final class ShortcutsFilterHold {
    private struct Asked: Equatable {
        let text: String
        let layer: String
        let segment: ShortcutsSegment
    }

    private var asked: Asked?
    private var shown: Set<String> = []
    /// The rows opened under this text, drawn and counted as no match.
    private var opened: Set<String> = []
    /// The binding rows seen, by id; one that joins them was added
    /// under the filter.
    private var known: Set<String> = []
    private var reloads = 0

    func filter(
        _ text: String,
        layer: String,
        segment: ShortcutsSegment,
        open: String? = nil,
        reloads: Int = 0,
        words: @autoclosure () -> ShortcutQueryWords,
        entries: @autoclosure () -> [ShortcutsFilterEntry]
    ) -> ShortcutsFilter {
        let text = text.trimmed
        guard !text.isEmpty else {
            asked = nil
            return .off
        }
        let query = ShortcutQuery(text, words: words())
        let entries = entries()
        let ids = Set(entries.filter(\.isBinding).map(\.id))
        let matched = Set(entries.filter { $0.matches(query) }.map(\.id))
        let now = Asked(text: text, layer: layer, segment: segment)
        if now == asked {
            shown.formUnion(matched)
            // A first row is one row; more at once is a reload.
            let fresh =
                reloads == self.reloads ? ids.subtracting(known) : []
            if known.isEmpty ? fresh.count == 1 : fresh != ids {
                shown.formUnion(fresh)
            }
            known = ids
        } else {
            asked = now
            shown = matched
            opened = []
            known = ids
        }
        self.reloads = reloads
        if let open { opened.insert(open) }
        let drawn = shown.union(opened)
        let here = entries.filter {
            drawn.contains($0.id) && $0.part.segments.contains(segment)
        }
        return ShortcutsFilter(
            text: text,
            ids: Set(here.map(\.id)),
            keys: Set(here.compactMap(\.key)),
            parts: Set(here.map(\.part)),
            count: here.count { $0.counts && shown.contains($0.id) },
            foundNone: !here.contains { shown.contains($0.id) },
            elsewhere: entries.count {
                $0.counts && matched.contains($0.id)
                    && !$0.part.segments.contains(segment)
            }
        )
    }
}
