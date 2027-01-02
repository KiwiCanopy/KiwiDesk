import Foundation

/// The place a window left in a Space's row and still counts in
/// (#4236), for a departure `DepartedSlot` does not record.
struct RowPlace: Sendable, Equatable, Codable {
    var space: SpaceID
    /// The arrangement that Space belongs to.
    var arrangement: HeldOrigin.Arrangement?
    /// The Desktop that row is on, where one was read.
    var desktop: SkyLight.SpaceID?
    /// Nil until it first leaves the row.
    var rank: Int?
    /// What its Track break was as it left.
    var trackBreak: Space.BreakProvenance = .member
    /// The member that column went to, as `DepartedSlot.handedTo`.
    var handedTo: WindowID?
    var share: WindowShare?
    /// The shared Scrolling column it left (#4619).
    var column: ColumnID?
}
