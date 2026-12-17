import KiwiDeskCore

extension Array where Element == ShelfLook {
    /// The user's looks as stored, newest first: the store appends a
    /// new look and keeps a renamed or saved-over one in place
    /// (#2943). Simple's look line and the look picker (#3966) read it.
    var newestFirst: [ShelfLook] { reversed() }
}
