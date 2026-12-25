import Foundation

/// The history's list, newest copy first (#4167). Pure: the store
/// owns the files its blobs name, and deletes those an item that
/// left the list named.
struct ClipboardIndex: Codable, Equatable, Sendable {
    private(set) var items: [ClipboardItem] = []

    enum CodingKeys: String, CodingKey {
        case items
    }

    init(items: [ClipboardItem] = []) {
        for item in items.reversed() { insert(item) }
    }

    subscript(id: UUID) -> ClipboardItem? {
        items.first { $0.id == id }
    }

    /// Every sealed file the list names.
    var blobNames: Set<String> {
        Set(items.lazy.flatMap(\.blobs).map(\.name))
    }

    /// The item a copy with this content repeats.
    func identical(kind: ClipboardKind, digest: Data) -> ClipboardItem? {
        items.first { $0.kind == kind && $0.digest == digest }
    }

    /// The newest item, where a text copied at `date` may replace
    /// it: a text, no favorite, copied inside `window` seconds.
    func mergeable(at date: Date, within window: TimeInterval)
        -> ClipboardItem?
    {
        guard window > 0, let newest = items.first,
            newest.kind == .text, !newest.isFavorite
        else { return nil }
        let age = date.timeIntervalSince(newest.date)
        return age >= 0 && age <= window ? newest : nil
    }

    /// Adds `item` at its date's place, ahead of an equal date.
    mutating func insert(_ item: ClipboardItem) {
        let place = items.firstIndex { $0.date <= item.date }
        items.insert(item, at: place ?? items.endIndex)
    }

    /// Copied again: the date and the app move to this copy, and
    /// the favorite stays.
    mutating func recopy(_ id: UUID, date: Date, sourceApp: String?) {
        guard let index = items.firstIndex(where: { $0.id == id })
        else { return }
        var item = items.remove(at: index)
        item.date = date
        item.sourceApp = sourceApp
        insert(item)
    }

    mutating func setFavorite(_ id: UUID, _ isFavorite: Bool) {
        guard let index = items.firstIndex(where: { $0.id == id })
        else { return }
        items[index].isFavorite = isFavorite
    }

    /// Gives a text without formatting `blobs` as its own.
    mutating func addFormatting(_ blobs: [ClipboardBlob], to id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }),
            !items[index].hasFormatting
        else { return }
        items[index].blobs += blobs
    }

    mutating func remove(_ ids: Set<UUID>) {
        items.removeAll { ids.contains($0.id) }
    }

    /// Matches the list to the files `present`: an item goes whose
    /// original is missing, and only the entry of a missing preview
    /// or formatting.
    mutating func settle(present: Set<String>) {
        items = items.compactMap { item in
            var item = item
            item.blobs.removeAll { !present.contains($0.name) }
            let kept = item.kind == .files || item.blob(.original) != nil
            return kept ? item : nil
        }
    }

    /// Drops what is older than `interval`, favorites excepted.
    mutating func expire(now: Date, after interval: TimeInterval) {
        items.removeAll {
            !$0.isFavorite && $0.isExpired(now: now, after: interval)
        }
    }

    /// The items a clear of `dates` takes.
    func matching(
        _ dates: ClosedRange<Date>,
        includingFavorites: Bool
    ) -> [ClipboardItem] {
        items.filter {
            dates.contains($0.date) && (includingFavorites || !$0.isFavorite)
        }
    }
}
