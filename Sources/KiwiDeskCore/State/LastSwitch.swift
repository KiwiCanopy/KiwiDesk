import Foundation

/// The last switch that changed a Space on screen (#3821 ruling 24):
/// each area it changed with the Space shown there before, the Space
/// that had the focus, and the current lineup.
/// `focus_space_or_lineup_last` reverts it. A focus move alone is no
/// switch. Pure and actor-free; `noteSpaceVisits` feeds it, and it
/// is session-only, like the Space and lineup trails beside it.
public struct LastSwitch: Sendable, Equatable {
    /// What every area showed, and what had the focus, at the last
    /// `note`: what the next one compares with.
    private(set) var shown: [PlacementID: SpaceID] = [:]
    private(set) var focused: SpaceID?

    /// The changed areas' Spaces before the switch.
    public private(set) var before: [PlacementID: SpaceID] = [:]
    /// The Space focused before it.
    public private(set) var focusBefore: SpaceID?
    /// The lineup current before it, nil for none. Several can show
    /// whole at once, so the Spaces alone do not name it (ruling 12).
    public private(set) var lineupBefore: String?

    public init() {}

    /// Every area shows `now` and `active` has the focus; `lineup` is
    /// the one current until this reading. A change counts only where
    /// the Space shown before could show there again, which `remains`
    /// answers: one moved to another area was not switched away from.
    /// A reading after the areas themselves changed, or after the
    /// focused Space was dropped, is a new baseline and no switch:
    /// the Spaces left were placed anew, not switched to.
    public mutating func note(
        shown now: [PlacementID: SpaceID],
        focused active: SpaceID?,
        lineup: String?,
        remains: (SpaceID, PlacementID) -> Bool
    ) {
        defer { rebase(shown: now, focused: active) }
        guard focused != nil, Set(now.keys) == Set(shown.keys) else {
            return
        }
        let left = shown.filter { area, space in
            now[area] != space && remains(space, area)
        }
        guard !left.isEmpty else { return }
        before = left
        focusBefore = focused
        lineupBefore = lineup
    }

    /// A reading that is no switch, whatever it changed: a macOS
    /// Desktop switch or a screen change (#3821 ruling 24). The
    /// record stays.
    public mutating func rebase(
        shown now: [PlacementID: SpaceID],
        focused active: SpaceID?
    ) {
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

    /// A Space dropped: a later one under its name is another Space.
    /// Its area stays known, so the drop itself is no new area.
    public mutating func forget(_ space: SpaceID) {
        before = before.filter { $0.value != space }
        if focused == space { focused = nil }
        if focusBefore == space { focusBefore = nil }
    }
}
