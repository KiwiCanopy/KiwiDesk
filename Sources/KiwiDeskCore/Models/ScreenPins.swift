import Foundation

/// A profile's Screen pins at every screen count it knows (#3644):
/// per Space, at most one number per count, so a Space may sit on
/// Screen 2 at two screens and on Screen 1 at one. Stored as
/// `{"A": ["1/1", "2/2"]}`; a Space with two numbers of one count,
/// or with none, refuses the file. A reader takes one count's view
/// through `ScreenOrder`, the one crossing, never the whole map.
public struct ScreenPins: Equatable, Sendable, Codable {
    /// Each pinned Space's numbers, ascending, one per count.
    public private(set) var slots: [SpaceID: [ScreenSlotKey]] = [:]

    public init() {}

    /// The pins `view` names, each at its own key's count.
    public init(_ view: [SpaceID: ScreenSlotKey]) {
        for (space, slot) in view { pin(space, to: slot) }
    }

    /// Every Space with a pin at some count.
    public var spaces: Dictionary<SpaceID, [ScreenSlotKey]>.Keys {
        slots.keys
    }

    public var isEmpty: Bool { slots.isEmpty }

    /// The pins of `count` screens, one number per Space.
    public func view(count: Int) -> [SpaceID: ScreenSlotKey] {
        slots.compactMapValues { $0.first { $0.count == count } }
    }

    /// `view` as `count`'s pins: every pin of that count goes, the
    /// view's take their place, and every other count's stay.
    public mutating func replace(
        count: Int,
        with view: [SpaceID: ScreenSlotKey]
    ) {
        for space in Array(slots.keys) { unpin(space, count: count) }
        for (space, slot) in view where slot.count == count {
            pin(space, to: slot)
        }
    }

    /// Pins `space` to `slot` at `slot`'s count, replacing that
    /// count's pin alone.
    public mutating func pin(_ space: SpaceID, to slot: ScreenSlotKey) {
        var kept = (slots[space] ?? []).filter { $0.count != slot.count }
        kept.append(slot)
        slots[space] = kept.sorted()
    }

    /// Drops `space`'s pin of `count` screens.
    public mutating func unpin(_ space: SpaceID, count: Int) {
        guard let kept = slots[space]?.filter({ $0.count != count })
        else { return }
        slots[space] = kept.isEmpty ? nil : kept
    }

    /// Drops every pin of `space`, whatever its count.
    public mutating func removeAll(of space: SpaceID) {
        slots[space] = nil
    }

    /// `space`'s pins under `other`, an earlier holder's replaced.
    public mutating func move(_ space: SpaceID, to other: SpaceID) {
        guard let moved = slots.removeValue(forKey: space) else { return }
        slots[other] = moved
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode([SpaceID: [ScreenSlotKey]].self)
        for (space, keys) in raw {
            let counts = keys.map(\.count)
            guard !keys.isEmpty, Set(counts).count == counts.count else {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription:
                        "Space \(space.raw) needs one screen number per "
                        + "screen count"
                )
            }
            slots[space] = keys.sorted()
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(slots)
    }
}
