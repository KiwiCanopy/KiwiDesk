import Foundation

/// Finds in a long text what `JumpSearch.nameMatch` finds in a name
/// (#4167). `String`'s own search takes about 0.3 s for one megabyte
/// and `NSString`'s a tenth of that, but `NSString` would also match
/// half a character. So it proposes places, and `String` decides on
/// the few characters around each.
struct ClipboardTextSearch {
    /// UTF-16 units between two looks at the task, so a letter typed
    /// since ends the search inside a long text too.
    static let step = 65_536

    private let needle: String
    /// As `NSString` finds it everywhere: it folds the text alone.
    private let folded: String
    private let step: Int

    init(_ query: String, step: Int = Self.step) {
        needle = query.trimmingCharacters(in: .whitespaces)
        folded = needle.folding(options: JumpSearch.options, locale: nil)
        self.step = step
    }

    /// The first match. Throws where the task was cancelled.
    func firstMatch(in text: String) throws -> Range<String.Index>? {
        guard !needle.isEmpty else { return nil }
        // Marks alone fold to nothing.
        guard !folded.isEmpty, text.utf8.count > step else {
            return text.range(of: needle, options: JumpSearch.options)
        }
        let whole = text as NSString
        // A match that starts in one step may end in the next.
        let reach = 4 * folded.utf16.count + 64
        var from = 0
        while from < whole.length {
            try Task.checkCancellation()
            let next = min(from + step, whole.length)
            let part = NSRange(
                location: from,
                length: min(next + reach, whole.length) - from
            )
            let match =
                Self.isVoicedHalfWidth(whole, part)
                ? text.range(
                    of: needle,
                    options: JumpSearch.options,
                    range: characters(at: part, in: text)
                )
                : firstMatch(from: from, to: next, part, whole, text)
            if let match { return match }
            from = next
        }
        return nil
    }

    /// `NSString` keeps the voicing mark of a half-width ｶﾞ, which
    /// `String` ignores like any accent.
    private static func isVoicedHalfWidth(
        _ whole: NSString,
        _ part: NSRange
    ) -> Bool {
        ["\u{FF9E}", "\u{FF9F}"].contains {
            whole.range(of: $0, options: .literal, range: part).location
                != NSNotFound
        }
    }

    private func firstMatch(
        from start: Int,
        to next: Int,
        _ part: NSRange,
        _ whole: NSString,
        _ text: String
    ) -> Range<String.Index>? {
        var from = start
        while from < next {
            let place = whole.range(
                of: folded,
                options: JumpSearch.options,
                range: NSRange(location: from, length: part.upperBound - from)
            )
            guard place.location < next else { return nil }
            let around = characters(at: place, in: text)
            let end = text.index(
                around.upperBound,
                offsetBy: needle.count,
                limitedBy: text.endIndex
            )
            if let match = text.range(
                of: needle,
                options: JumpSearch.options,
                range: around.lowerBound..<(end ?? text.endIndex)
            ) {
                return match
            }
            from = place.location + 1
        }
        return nil
    }

    /// The whole characters `range` touches.
    private func characters(
        at range: NSRange,
        in text: String
    ) -> Range<String.Index> {
        let units = text.utf16
        let start = units.index(units.startIndex, offsetBy: range.location)
        let end = units.index(start, offsetBy: range.length)
        return text.rangeOfComposedCharacterSequences(for: start..<end)
    }
}
