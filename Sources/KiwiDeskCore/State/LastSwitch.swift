import Foundation

/// The last switch that changed a Space on screen (#3821 ruling 24):
/// each area it changed with the Space shown there before, the Space
/// that had the focus, and the current lineup.
/// `focus_space_or_lineup_last` reverts it. Pure and actor-free;
/// `KiwiCore.recordingSwitch` is its one recorder, and it is
/// session-only, like the Space and lineup trails beside it.
public struct LastSwitch: Sendable, Equatable {
    /// The changed areas' Spaces before the switch.
    public private(set) var before: [PlacementID: SpaceID] = [:]
    /// The Space focused before it.
    public private(set) var focusBefore: SpaceID?
    /// The lineup current before it, nil for none. Several can show
    /// whole at once, so the Spaces alone do not name it (ruling 12).
    public private(set) var lineupBefore: String?

    public init() {}

    /// An act took the areas from `left` to `now`. `focused` and
    /// `lineup` are the ones before it. A change counts only where the
    /// Space shown before could show there again, which `remains`
    /// answers: one moved to another area was not switched away from.
    /// An act that changed no area, as a focus move, is no switch and
    /// keeps the record.
    public mutating func record(
        from left: [PlacementID: SpaceID],
        to now: [PlacementID: SpaceID],
        focused: SpaceID?,
        lineup: String?,
        remains: (SpaceID, PlacementID) -> Bool
    ) {
        let changed = left.filter { area, space in
            now[area].map { $0 != space } ?? false
                && remains(space, area)
        }
        guard !changed.isEmpty else { return }
        before = changed
        focusBefore = focused
        lineupBefore = lineup
    }

    /// A held Space renumbered: the record follows it.
    public mutating func rekey(_ old: SpaceID, to new: SpaceID) {
        before = before.mapValues { $0 == old ? new : $0 }
        if focusBefore == old { focusBefore = new }
    }

    /// A temporary lineup's new name (#4234).
    mutating func renameLineup(_ old: String, to new: String) {
        if lineupBefore == old { lineupBefore = new }
    }

    /// A Space dropped: a later one under its name is another Space.
    public mutating func forget(_ space: SpaceID) {
        before = before.filter { $0.value != space }
        if focusBefore == space { focusBefore = nil }
    }
}

/// A last switch a follow of our own recorded, and the one before it.
struct OwnSwitch {
    let before: LastSwitch
    let after: LastSwitch
}
