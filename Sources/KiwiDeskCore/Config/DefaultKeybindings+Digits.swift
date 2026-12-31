import Foundation

/// The digit rows of the Spaces: which one gets which key, in a
/// seed and in a top-up.
extension DefaultKeybindings {
    /// Additive top-up of missing space digit rows (#485, #1797):
    /// each Space verb with no row in `existing` takes its digit
    /// when that combo is free, and otherwise stays unbound. A
    /// Space named 1–10 claims its own number first; any other
    /// takes its place among the first ten. The tenth gets none, its
    /// `0` going through the temporary Spaces, and a `T` name gets none and
    /// counts as no place (#4530). Rows land on `base`
    /// (#2460). Combo identity is by parsed `KeyCombo` as
    /// registered, so `ctrl+alt+6` counts as taken and a Hyper row
    /// holds its bare chord (#1870).
    public static func digitTopUp(
        existing: [KeyBinding],
        spaces: [SpaceID],
        base: ShortcutBase
    ) -> [KeyBinding] {
        var taken = Set(
            existing.compactMap {
                KeyCombo.parse($0.combo)?.registered
            }
        )
        let bound = Set(
            existing.compactMap { SpaceLuaArg.target(of: $0.lua) }
        )
        let slots = topUpDigits(digitSpaces(spaces))
            .filter { $0.digit != tenthDigit }
        // A numbered Space's own digit stays its own even when that
        // Space needs nothing, so a positional Space never takes it.
        let reserved = Set(
            slots.filter(\.own).flatMap {
                candidates(digit: $0.digit, space: $0.space, base: base)
                    .compactMap { KeyCombo.parse($0.combo)?.registered }
            }
        )
        var rows: [KeyBinding] = []
        for slot in slots {
            for row in candidates(
                digit: slot.digit,
                space: slot.space,
                base: base
            ) {
                guard let combo = KeyCombo.parse(row.combo)?.registered,
                    let action = SpaceLuaArg.target(of: row.lua),
                    !bound.contains(action),
                    slot.own || !reserved.contains(combo),
                    taken.insert(combo).inserted
                else { continue }
                rows.append(row)
            }
        }
        return rows
    }

    private static func candidates(
        digit: String,
        space: SpaceID,
        base: ShortcutBase
    ) -> [KeyBinding] {
        [
            focusSpaceRow(digit: digit, space: space),
            moveSpaceRow(digit: digit, space: space),
            followSpaceRow(digit: digit, space: space),
        ].map(base.rebased)
    }

    /// The digit each Space tops up on: a Space named 1–10 its own
    /// number (`0` for 10), listed first so no other Space can take
    /// it; any other Space its position within the capacity.
    private static func topUpDigits(
        _ spaces: [SpaceID]
    ) -> [(digit: String, space: SpaceID, own: Bool)] {
        let own: [(String, SpaceID)] = spaces.compactMap { space in
            ownDigit(of: space).map { ($0, space) }
        }
        let owners = Set(own.map(\.1))
        let positional: [(String, SpaceID)] = spaces.enumerated()
            .compactMap {
                owners.contains($0.element) || $0.offset >= digitCapacity
                    ? nil
                    : (
                        $0.offset + 1 == digitCapacity
                            ? tenthDigit : String($0.offset + 1),
                        $0.element
                    )
            }
        return own.map { ($0.0, $0.1, true) }
            + positional.map { ($0.0, $0.1, false) }
    }

    /// The digit keys there are, `1`…`9` and `0` (#466): what the
    /// Desktop rows and the starter setup's budget count by. Default
    /// Space rows stop one short (#4530).
    public static let digitCapacity = 10

    private static let tenthDigit = "0"

    /// The digit a Space named 1–10 owns (`0` for 10), or nil — the
    /// one mapping the top-up and `NavigationChords` share (#1807).
    public static func ownDigit(of space: SpaceID) -> String? {
        guard let number = Int(space.raw),
            (1...digitCapacity).contains(number)
        else { return nil }
        return number == digitCapacity ? tenthDigit : String(number)
    }

    /// The Spaces a digit by place counts: no `T` name, kept or
    /// temporary (#4530).
    private static func digitSpaces(_ spaces: [SpaceID]) -> [SpaceID] {
        spaces.filter { $0.temporarySeriesNumber == nil }
    }

    /// The Spaces a seed gives a digit, by place: nine, `0` going
    /// through the temporary ones (#4530).
    static func numbered(_ spaces: [SpaceID]) -> [(String, SpaceID)] {
        digitSpaces(spaces).prefix(digitCapacity - 1).enumerated().map {
            (String($0.offset + 1), $0.element)
        }
    }

    /// The `0` rows a setup seeded before #4530 may still hold for its
    /// tenth Space: the shipped chords the base switch knows them by.
    public static func tenthSpaceRows(
        _ spaces: [SpaceID],
        base: ShortcutBase
    ) -> [KeyBinding] {
        topUpDigits(digitSpaces(spaces))
            .filter { $0.digit == tenthDigit }
            .flatMap {
                candidates(digit: $0.digit, space: $0.space, base: base)
            }
    }
}
