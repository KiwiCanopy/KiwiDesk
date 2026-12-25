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
        return index[id]?.blob(role).flatMap { data(in: $0, seal: seal) }
    }

    private func data(in blob: ClipboardBlob, seal: ClipboardSeal) -> Data? {
        guard let file = try? vault.readBlob(blob.name) else { return nil }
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

    /// The texts of `ids` from the first on, as many as fit `bytes`
    /// and never fewer than one, so a search asks again for the rest
    /// and a copy is recorded in between. nil is one that does not
    /// open.
    func texts(of ids: ArraySlice<UUID>, upTo bytes: Int) throws
        -> [String?]
    {
        guard opened != nil else { throw NotOpen() }
        var out: [String?] = []
        var size = 0
        for id in ids {
            guard out.isEmpty || size < bytes else { break }
            let text = try text(of: id)
            size += text?.utf8.count ?? 0
            out.append(text)
        }
        return out
    }

    /// A text item's formatting, less what does not open.
    func formatting(of id: UUID) throws -> [ClipboardFormatting] {
        guard let opened else { throw NotOpen() }
        return (opened.index[id]?.formattingBlobs ?? []).compactMap { blob in
            data(in: blob, seal: opened.seal)
                .map { ClipboardFormatting(type: blob.type, data: $0) }
        }
    }

    /// What a pick puts back on the pasteboard, nil where the item
    /// or its bytes are gone.
    func content(of id: UUID) throws -> ClipboardCopy.Content? {
        guard let opened else { throw NotOpen() }
        guard let item = opened.index[id] else { return nil }
        switch item.kind {
        case .text:
            let formatting = try formatting(of: id)
            return try text(of: id).map { .text($0, formatting: formatting) }
        case .files: return .files(item.files)
        case .image:
            guard let blob = item.blob(.original), let data = try data(of: id)
            else { return nil }
            return .image(data, type: blob.type, preview: nil)
        }
    }
}
