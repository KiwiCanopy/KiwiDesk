import Foundation

/// A profile's Space arrangement on the live screens (#3294): what
/// the tour's replace of a preset writes, and what its Revert puts
/// back. Everything else in the profile — rules, layers, settings,
/// the look, Desktop bindings — is no part of it.
public struct SpaceSet: Sendable, Equatable {
    public let spaces: [SpaceID]
    public let spaceModes: [SpaceID: LayoutMode]
    /// Each pinned Space's screen numbers, as stored (#3647): one
    /// per screen count (#3644).
    public let pins: ScreenPins
    /// The screen count the set was laid out at: the count whose pins
    /// it replaces, and whose view a draft takes.
    public let count: Int
    public let fallbackSpace: SpaceID?
    /// The profile's lineups, cells and focus, for a Revert to put
    /// back (#3821); nil for a preset, which declares none and only
    /// takes the cells of the Spaces it leaves out.
    public let lineups: [Lineup]?

    public init(
        spaces: [SpaceID],
        spaceModes: [SpaceID: LayoutMode],
        pins: ScreenPins,
        count: Int,
        fallbackSpace: SpaceID? = nil,
        lineups: [Lineup]? = nil
    ) {
        self.spaces = spaces
        self.spaceModes = spaceModes
        self.pins = pins
        self.count = count
        self.fallbackSpace = fallbackSpace
        self.lineups = lineups
    }

    /// `current` once this set replaced its Spaces.
    func lineups(replacing current: [Lineup]) -> [Lineup] {
        if let lineups { return lineups }
        var kept = current
        for space in Set(current.flatMap(\.cells.values))
        where !spaces.contains(space) {
            kept.removeSpace(space)
        }
        return kept
    }
}

extension Profile {
    /// This profile's arrangement with all its pins, at every count,
    /// so a Revert restores them all; `count` is the connected one.
    func spaceSet(count: Int) -> SpaceSet {
        SpaceSet(
            spaces: orderedSpaces,
            spaceModes: spaceModes,
            pins: spaceMonitorMap,
            count: count,
            fallbackSpace: fallbackSpace,
            lineups: lineups ?? []
        )
    }

    /// Replaces the arrangement, its pins included: `order`'s count's
    /// pins become `set`'s, every count `set` carries takes its pins,
    /// and another count's pin stays for a Space `set` keeps (#3644).
    mutating func replaceSpaces(with set: SpaceSet, order: ScreenOrder) {
        var pins = ScreenPins()
        for (space, slots) in spaceMonitorMap.slots
        where set.spaces.contains(space) {
            for slot in slots where slot.count != order.count {
                pins.pin(space, to: slot)
            }
        }
        for (space, slots) in set.pins.slots {
            for slot in slots { pins.pin(space, to: slot) }
        }
        spaces = set.spaces
        spaceModes = set.spaceModes
        fallbackSpace = set.fallbackSpace
        replacePins(with: pins)
        let kept = set.lineups(replacing: lineups ?? [])
        lineups = kept.isEmpty ? nil : kept
    }
}
