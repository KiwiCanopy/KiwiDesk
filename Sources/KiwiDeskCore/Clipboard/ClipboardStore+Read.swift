import Foundation

/// What the store answers about what it keeps (#4167).
extension ClipboardStore {
    /// A question or a change met a closed or unavailable store: its
    /// history may still be on disk, so it never reads as empty.
    struct NotOpen: Error, Equatable {}

    /// Newest copy first.
    var items: [ClipboardItem] {
        get throws {
            guard let opened else { throw NotOpen() }
            return opened.index.items
        }
    }

    /// An item's bytes, opened; nil where it has none of that role
    /// or the file does not open.
    func data(
        of id: UUID,
        _ role: ClipboardBlob.Role = .original
    ) throws -> Data? {
        guard let (seal, index) = opened else { throw NotOpen() }
        guard let blob = index[id]?.blob(role),
            let file = try? vault.readBlob(blob.name)
        else { return nil }
        return try? seal.open(
            file,
            name: blob.name,
            knows: ClipboardSeal.format
        )
    }

    /// A text item's whole text.
    func text(of id: UUID) throws -> String? {
        guard let opened else { throw NotOpen() }
        guard opened.index[id]?.kind == .text else { return nil }
        return try data(of: id).map { String(decoding: $0, as: UTF8.self) }
    }

    /// What a pick puts back on the pasteboard, nil where the item
    /// or its bytes are gone.
    func content(of id: UUID) throws -> ClipboardCopy.Content? {
        guard let opened else { throw NotOpen() }
        guard let item = opened.index[id] else { return nil }
        switch item.kind {
        case .text: return try text(of: id).map { .text($0) }
        case .files: return .files(item.files)
        case .image:
            guard let blob = item.blob(.original), let data = try data(of: id)
            else { return nil }
            return .image(data, type: blob.type, preview: nil)
        }
    }
}
