import KiwiDeskCore

/// The rows the filter holds on the page. Matches are worked out
/// afresh when the text, the layer or the part changes; after that a
/// row may join and never leaves, so one being recorded, cleared or
/// added stays under the hand working on it (#4152). A reload gives
/// every binding a new id, so those are worked out afresh. Not observed:
/// the section's own body reads and advances it, and asking twice
/// answers the same.
@MainActor
final class ShortcutsFilterHold {
    private struct Asked: Equatable {
        let text: String
        let layer: String
        let segment: ShortcutsSegment
    }

    private var asked: Asked?
    private var shown: Set<String> = []
    /// The binding rows seen, by id; one that joins them was added
    /// under the filter.
    private var known: Set<String> = []

    func filter(
        _ text: String,
        layer: String,
        segment: ShortcutsSegment,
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
            let fresh = ids.subtracting(known)
            if known.isEmpty ? fresh.count == 1 : fresh != ids {
                shown.formUnion(fresh)
            }
            known = ids
        } else {
            asked = now
            shown = matched
            known = ids
        }
        let here = entries.filter {
            shown.contains($0.id) && $0.part.segments.contains(segment)
        }
        return ShortcutsFilter(
            text: text,
            ids: Set(here.map(\.id)),
            keys: Set(here.compactMap(\.key)),
            parts: Set(here.map(\.part)),
            count: here.count { $0.counts },
            elsewhere: entries.count {
                $0.counts && matched.contains($0.id)
                    && !$0.part.segments.contains(segment)
            }
        )
    }
}
