import Foundation

/// Finds in a long text what `JumpSearch.nameMatch` finds in a name
/// (#4167), save for a typed "ß", "ﬁ" or a Hindi conjunct such as
/// "क्ष", which `String` also finds in its first letter followed by
/// any character.
/// `String`'s own search takes about 0.3 s for one megabyte and
/// `NSString`'s a tenth of that, but `NSString` would also match half
/// a character. So it proposes places, and `String` decides on the
/// few characters around each.
struct ClipboardTextSearch {
    /// UTF-16 units between two looks at the task, so a letter typed
    /// since ends the search inside a long text too.
    static let step = 65_536
    /// Places `String` may refuse before it searches the rest of the
    /// text itself: each costs a look at the characters around it.
    static let refusals = 32

    private let needle: String
    /// As `NSString` finds it everywhere: it folds the text alone.
    private let folded: String
    private let step: Int
    /// Throws where the search is to stop.
    private let check: () throws -> Void

    init(
        _ query: String,
        step: Int = Self.step,
        check: @escaping () throws -> Void = { try Task.checkCancellation() }
    ) {
        needle = query.trimmingCharacters(in: .whitespaces)
        folded = needle.folding(options: JumpSearch.options, locale: nil)
        self.step = step
        self.check = check
    }

    /// The first match. Throws where the task was cancelled.
    func firstMatch(in text: String) throws -> Range<String.Index>? {
        guard !needle.isEmpty else { return nil }
        // Marks alone fold to nothing.
        guard !folded.isEmpty else {
            return text.range(of: needle, options: JumpSearch.options)
        }
        let whole = text as NSString
        // A match that starts in one step may end in the next.
        let reach = 4 * folded.utf16.count + 64
        var from = 0
        var refused = isEmojiPart ? Self.refusals : 0
        while from < whole.length {
            try check()
            let next = min(from + step, whole.length)
            let part = NSRange(
                location: from,
                length: min(next + reach, whole.length) - from
            )
            let match =
                refused >= Self.refusals
                    || Self.isVoicedHalfWidth(whole, part)
                ? slowMatch(in: part, text)
                : try firstMatch(
                    from: from,
                    to: next,
                    part,
                    whole,
                    text,
                    &refused
                )
            if let match { return match }
            from = next
        }
        return nil
    }

    /// `String` ignores a skin tone, which `NSString` keeps, and in a
    /// long run of flags each place would cost a look at all of them.
    private var isEmojiPart: Bool {
        needle.unicodeScalars.contains {
            $0.properties.isEmojiModifier
                || ("\u{1F1E6}"..."\u{1F1FF}").contains($0)
        }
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

    /// `String`'s own search of `part`, on a copy: in place, a start
    /// inside a long run of flags takes it seconds.
    private func slowMatch(
        in part: NSRange,
        _ text: String
    ) -> Range<String.Index>? {
        let place = characters(at: part, in: text)
        let copy = String(text[place])
        guard
            let found = copy.range(of: needle, options: JumpSearch.options)
        else { return nil }
        let bytes = copy.utf8
        let from = text.utf8.index(
            place.lowerBound,
            offsetBy: bytes.distance(
                from: bytes.startIndex,
                to: found.lowerBound
            )
        )
        let length = bytes.distance(
            from: found.lowerBound,
            to: found.upperBound
        )
        return from..<text.utf8.index(from, offsetBy: length)
    }

    private func firstMatch(
        from start: Int,
        to next: Int,
        _ part: NSRange,
        _ whole: NSString,
        _ text: String,
        _ refused: inout Int
    ) throws -> Range<String.Index>? {
        var from = start
        while from < next {
            guard refused < Self.refusals else {
                let rest = part.upperBound - from
                return slowMatch(
                    in: NSRange(location: from, length: rest),
                    text
                )
            }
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
            try check()
            refused += 1
            from = place.location + 1
        }
        return nil
    }

    /// The whole characters `range`, never an empty one, touches.
    /// Its two ends alone are looked at, so a whole step costs no more.
    private func characters(
        at range: NSRange,
        in text: String
    ) -> Range<String.Index> {
        let units = text.utf16
        let first = units.index(units.startIndex, offsetBy: range.location)
        let last = units.index(first, offsetBy: range.length - 1)
        return text.rangeOfComposedCharacterSequence(at: first)
            .lowerBound..<text.rangeOfComposedCharacterSequence(at: last)
            .upperBound
    }
}
