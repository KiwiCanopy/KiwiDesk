import Foundation

/// The ranking Jump to window filters by (#1875 ▸ Ruling), one
/// section at a time — open windows, minimized ones, hidden apps:
/// an app name that starts with the query, then one that contains
/// it, then a title word that starts with it, then a title that
/// contains it — each tier in the order the entries came, which
/// is most recently used first. A hidden-app row matches by name
/// alone. Case- and accent-insensitive; no fuzzy initials. Pure,
/// so the panel and its tests share it.
public enum JumpSearch {
    /// One surviving row and where its text matched — ranges into
    /// the entry's own `app` and `title`, never a folded copy.
    public struct Match: Sendable, Equatable {
        public let entry: JumpEntry
        public let appRange: Range<String.Index>?
        public let titleRange: Range<String.Index>?
    }

    /// `entries` filtered and ranked by `query`; for a blank one
    /// every entry in order and unmarked, those under More windows
    /// together after the open ones (#4539).
    public static func matches(
        _ entries: [JumpEntry],
        query: String
    ) -> [Match] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isBlank(query) else {
            return entries.enumerated().sorted {
                restOrder($0.element, $0.offset)
                    < restOrder($1.element, $1.offset)
            }.map {
                Match(entry: $0.element, appRange: nil, titleRange: nil)
            }
        }
        let ranked = entries.enumerated().compactMap {
            offset,
            entry -> (tier: Int, offset: Int, match: Match)? in
            guard let (tier, match) = rank(entry, needle) else {
                return nil
            }
            return (tier, offset, match)
        }
        return ranked.sorted {
            $0.tier != $1.tier ? $0.tier < $1.tier : $0.offset < $1.offset
        }.map(\.match)
    }

    /// The panel's sections in order: an extra window (#4525) ranks
    /// after the open ones, and the pocket (#2446) last. Each but the
    /// open and the extra ones draws a header.
    private enum Section: Int, CaseIterable {
        case open, extra, minimized, hidden, pocketed

        init(_ entry: JumpEntry) {
            if entry.isPocketed {
                self = .pocketed
            } else if entry.isHiddenApp {
                self = .hidden
            } else if entry.tier == .minimized {
                self = .minimized
            } else {
                self = entry.isExtra ? .extra : .open
            }
        }
    }

    /// `entry`'s section, the lens's apps ahead of the other apps
    /// (#2103 ruling 36), so no match quality lifts a row out of it.
    private static func section(_ entry: JumpEntry) -> Int {
        Section(entry).rawValue
            + (entry.isOtherApp ? Section.allCases.count : 0)
    }

    /// Where `entry` sorts while nothing is typed: by section, with
    /// More windows one section whatever the lens, after the extra
    /// windows and ordered inside as the sections are.
    private static func restOrder(
        _ entry: JumpEntry,
        _ offset: Int
    ) -> (Int, Int, Int) {
        let own = section(entry)
        return entry.isUnderMore
            ? (Section.extra.rawValue * 2 + 1, own, offset)
            : (own * 2, 0, offset)
    }

    /// The tier `entry` ranks in for `needle`, nil where nothing
    /// matches. Each section takes its own four tiers, after the
    /// sections ahead of it.
    private static func rank(
        _ entry: JumpEntry,
        _ needle: String
    ) -> (Int, Match)? {
        let floor = section(entry) * 4
        if let (tier, range) = nameMatch(needle, in: entry.app) {
            return (
                floor + tier,
                Match(entry: entry, appRange: range, titleRange: nil)
            )
        }
        guard !entry.isHiddenApp, let range = find(needle, in: entry.title)
        else {
            return nil
        }
        let word = wordStart(needle, in: entry.title)
        return (
            floor + (word == nil ? 3 : 2),
            Match(entry: entry, appRange: nil, titleRange: word ?? range)
        )
    }

    /// Whether `query` searches for nothing: empty, or spaces alone
    /// (#4344).
    public static func isBlank(_ query: String) -> Bool {
        query.allSatisfy(\.isWhitespace)
    }

    /// How an app name matches `query`: tier 0 where it starts the
    /// name, 1 where it is inside it, with the matched range; nil
    /// for no match or a blank query. KiwiHub's Applications rows
    /// rank by it (#3704), so one matcher ranks every name.
    public static func nameMatch(
        _ query: String,
        in name: String
    ) -> (tier: Int, range: Range<String.Index>)? {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isBlank(query), let range = find(needle, in: name) else {
            return nil
        }
        return (range.lowerBound == name.startIndex ? 0 : 1, range)
    }

    static let options: String.CompareOptions = [
        .caseInsensitive, .diacriticInsensitive, .widthInsensitive,
    ]

    private static func find(
        _ needle: String,
        in text: String
    ) -> Range<String.Index>? {
        text.range(of: needle, options: options)
    }

    /// The first occurrence that begins a word: at the start, or
    /// after a character that is neither a letter nor a digit.
    private static func wordStart(
        _ needle: String,
        in text: String
    ) -> Range<String.Index>? {
        var from = text.startIndex
        while let range = text.range(
            of: needle,
            options: options,
            range: from..<text.endIndex
        ) {
            if range.lowerBound == text.startIndex
                || !text[text.index(before: range.lowerBound)]
                    .isLetterOrDigit
            {
                return range
            }
            from = text.index(after: range.lowerBound)
        }
        return nil
    }
}

extension Character {
    fileprivate var isLetterOrDigit: Bool { isLetter || isNumber }
}
