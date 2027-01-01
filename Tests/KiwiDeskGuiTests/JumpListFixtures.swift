import KiwiDeskCore

@testable import KiwiDesk

/// The list's rows by kind, for assertions alone: a place in either is
/// no row index, since the line of More windows (#4539) is a row too.
extension JumpList {
    var results: [JumpSearch.Match] { rows.indices.compactMap(windowRow) }

    var appResults: [JumpAppMatch] { rows.indices.compactMap(appRow) }
}
