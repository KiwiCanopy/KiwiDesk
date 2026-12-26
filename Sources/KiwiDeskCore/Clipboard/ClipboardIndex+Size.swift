import Foundation

/// The size limit, which counts every stored byte: originals,
/// previews, formatting and the index itself (#4167 ▸ Settings).
extension ClipboardIndex {
    /// Why a new item cannot be kept. Nothing was evicted for it.
    enum Refusal: Error, Equatable {
        /// Larger than the limit on its own.
        case largerThanLimit
        /// The favorites leave no room, and they are never evicted.
        case favoritesFillLimit
    }

    /// The list as the sealed index stores it.
    func encoded() throws -> Data { try JSONEncoder().encode(self) }

    /// Everything stored, for an index file sealed at `overhead`
    /// bytes over its content.
    func storedBytes(overhead: Int) throws -> Int {
        try items.reduce(encoded().count + overhead) { $0 + $1.blobBytes }
    }

    /// What one item adds: its files, and its own entry with the
    /// comma after it.
    static func cost(of item: ClipboardItem) throws -> Int {
        try item.blobBytes + JSONEncoder().encode(item).count + 1
    }

    /// Whether the favorites alone leave no byte under `limit`.
    func favoritesFill(_ limit: Int?, overhead: Int) throws -> Bool {
        guard let limit, items.contains(where: \.isFavorite) else {
            return false
        }
        return try ClipboardIndex(items: items.filter(\.isFavorite))
            .storedBytes(overhead: overhead) >= limit
    }

    /// Drops the oldest items that are no favorites until all fits
    /// `limit`. `new` is the item being added: it is never dropped,
    /// and where even dropping every other would not make room, it
    /// is refused and the list left as it was. Without one, as much
    /// goes as may go.
    mutating func evict(
        toFit limit: Int?,
        overhead: Int,
        adding new: UUID? = nil
    ) throws {
        guard let limit else { return }
        var excess = try storedBytes(overhead: overhead) - limit
        guard excess > 0 else { return }
        var dropped: Set<UUID> = []
        for item in items.reversed()
        where !item.isFavorite && item.id != new {
            guard excess > 0 else { break }
            excess -= try Self.cost(of: item)
            dropped.insert(item.id)
        }
        if excess > 0, let new, let item = self[new] {
            let alone = try ClipboardIndex(items: [item])
                .storedBytes(overhead: overhead)
            throw alone > limit
                ? Refusal.largerThanLimit : .favoritesFillLimit
        }
        remove(dropped)
    }
}
