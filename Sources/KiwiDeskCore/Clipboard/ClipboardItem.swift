import Foundation

/// What a clipboard item holds (#4167).
public enum ClipboardKind: String, Codable, Sendable, CaseIterable {
    case text
    case image
    /// Locations only, never a copy of the files.
    case files
}

/// One sealed file of an item.
struct ClipboardBlob: Codable, Equatable, Sendable {
    enum Role: String, Codable, Sendable {
        case original
        case preview
        /// A text's formatting, one per type (`ClipboardFormatting`).
        case formatting
    }

    /// The file's name: random, never derived from the content.
    let name: String
    let role: Role
    /// The content's uniform type identifier.
    let type: String
    /// The file's size on disk, sealing included.
    let bytes: Int
}

/// One entry of the clipboard history. It is written only inside
/// the sealed index, so its date, app and preview are never on
/// disk in the clear. A change to its stored shape owes a bump of
/// `ClipboardSeal.format` and a crossing: an index that does
/// not decode is dropped with the whole history.
public struct ClipboardItem: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let kind: ClipboardKind
    /// When it was last copied.
    public internal(set) var date: Date
    /// The bundle ID in front at that copy, nil where none was or
    /// the copy came from another device.
    public internal(set) var sourceApp: String?
    public internal(set) var isFavorite: Bool
    /// A text's one-line preview, nil for the other kinds.
    public let preview: String?
    /// The copied files' locations, empty for the other kinds.
    public let files: [URL]
    /// The content's SHA-256, a text's formatting left out:
    /// identical copies share it.
    let digest: Data
    var blobs: [ClipboardBlob]

    enum CodingKeys: String, CodingKey {
        case id
        case kind
        case date
        case sourceApp = "source_app"
        case isFavorite = "favorite"
        case preview
        case files
        case digest
        case blobs
    }

    /// The one file of `role`; formatting has several, so it is
    /// asked for through `formattingBlobs`.
    func blob(_ role: ClipboardBlob.Role) -> ClipboardBlob? {
        blobs.first { $0.role == role }
    }

    /// Whether a text has formatting, so a plain paste differs.
    public var hasFormatting: Bool { !formattingBlobs.isEmpty }

    var formattingBlobs: [ClipboardBlob] {
        blobs.filter { $0.role == .formatting }
    }

    func isExpired(now: Date, after interval: TimeInterval) -> Bool {
        date < now.addingTimeInterval(-interval)
    }

    /// The bytes of its files on disk.
    var blobBytes: Int { blobs.reduce(0) { $0 + $1.bytes } }
}
