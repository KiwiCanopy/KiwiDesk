import Foundation

/// One row of a stored shape's format history (#4008): the format
/// a bump introduced, the issue that ruled it (nil for an owner
/// ruling with no issue, named in a comment on the row) and the
/// `ConfigMigration` floors that name this format. A bump with no
/// step, refused or withdrawn, has no floors.
/// `ConfigMigrationFloorCensusTests` reads every table.
struct FormatBump: Sendable, Equatable {
    let format: Int
    let issue: Int?
    let floors: [String]

    static func bump(
        _ format: Int,
        _ issue: Int?,
        _ floors: String...
    ) -> FormatBump {
        FormatBump(format: format, issue: issue, floors: floors)
    }
}
