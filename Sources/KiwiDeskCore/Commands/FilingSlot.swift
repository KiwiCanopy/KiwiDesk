import Foundation

/// Where in its new Space's order a moved window enters, nil being
/// the Space's own rule.
enum FilingSlot: Equatable {
    /// An end of a non-Track Space's order (#3756); a Track Space
    /// keeps its own rule.
    case end(SpawnPlacement)
    /// Directly beside a member, in every layout (#4528).
    case beside(WindowID, NeighborSide)
    /// In a member's column, in a Scrolling Space (#4619).
    case sharing(WindowID, NeighborSide)
}
