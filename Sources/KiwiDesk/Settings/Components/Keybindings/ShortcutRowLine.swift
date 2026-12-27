import Foundation

/// The scroll target of a Personal row's line, which keeps its height
/// as the row opens; the row's own id spans what opened too.
enum ShortcutRowLine {
    static func target(_ row: UUID) -> String {
        "shortcut.line.\(row.uuidString)"
    }
}
