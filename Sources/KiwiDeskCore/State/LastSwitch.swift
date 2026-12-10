import Foundation

/// The last switch that changed a Space on screen (#3821 ruling 24):
/// each area it changed with the Space shown there before, and the
/// Space that had the focus. `focus_space_or_lineup_last` reverts
/// it. A focus move alone is no switch. Pure and actor-free;
/// `noteSpaceVisits` feeds it, and it is session-only, like the
/// Space and lineup trails beside it.
public struct LastSwitch: Sendable, Equatable {
    /// What every area showed, and what had the focus, at the last
    /// `note`: what the next one compares with.
    private(set) var shown: [PlacementID: SpaceID] = [:]
    private(set) var focused: SpaceID?

    /// The changed areas' Spaces before the switch.
    public private(set) var before: [PlacementID: SpaceID] = [:]
    /// The Space focused before it.
    public private(set) var focusBefore: SpaceID?

    public init() {}

    /// Every area shows `now` and `active` has the focus. A change
    /// counts only where the Space shown before could show there
    /// again, which `remains` answers: one deleted or moved to
    /// another area was not switched away from, nor does an area
    /// that came or went with its screen change anything.
    public mutating func note(
        shown now: [PlacementID: SpaceID],
        focused active: SpaceID?,
        remains: (SpaceID, PlacementID) -> Bool
    ) {
        let left = shown.filter { area, space in
            now[area] != nil && now[area] != space
                && remains(space, area)
        }
        if !left.isEmpty {
            before = left
            focusBefore = focused
        }
        shown = now
        focused = active
    }

    /// A held Space renumbered: the record follows it.
    public mutating func rekey(_ old: SpaceID, to new: SpaceID) {
        func renamed(_ space: SpaceID) -> SpaceID {
            space == old ? new : space
        }
        shown = shown.mapValues(renamed)
        before = before.mapValues(renamed)
        focused = focused.map(renamed)
        focusBefore = focusBefore.map(renamed)
    }
}
