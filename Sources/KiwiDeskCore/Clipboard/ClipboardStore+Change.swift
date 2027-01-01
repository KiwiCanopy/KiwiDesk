import Foundation

/// What changes the list besides a copy (#4167).
extension ClipboardStore {
    /// Drops what the settings no longer keep. Call it only with
    /// the user's settings in force: what it drops is gone. Answers
    /// whether it dropped anything.
    @discardableResult
    func cleanUp(now: Date, settings: ClipboardSettings) throws -> Bool {
        guard var next = opened?.index else { throw NotOpen() }
        try trim(&next, now: now, settings: settings)
        return try commitDeleting(next, forgetting: false)
    }

    /// The one rule for what the settings no longer keep.
    private func trim(
        _ index: inout ClipboardIndex,
        now: Date,
        settings: ClipboardSettings
    ) throws {
        index.expire(now: now, after: settings.removeAfter.interval)
        try evict(&index, settings: settings)
    }

    func favoritesFill(_ limit: Int?) throws -> Bool {
        guard let opened else { throw NotOpen() }
        return try opened.index.favoritesFill(
            limit,
            overhead: ClipboardSeal.overhead
        )
    }

    /// What a cleanup by `to` deletes and one by `from` keeps: an
    /// item already due is no loss of the change.
    func tally(
        from: ClipboardSettings,
        to: ClipboardSettings,
        now: Date
    ) throws -> ClipboardTally {
        guard let opened else { throw NotOpen() }
        var (before, after) = (opened.index, opened.index)
        try trim(&before, now: now, settings: from)
        try trim(&after, now: now, settings: to)
        let kept = Set(after.items.map(\.id))
        let lost = before.items.filter { !kept.contains($0.id) }
        return ClipboardTally(
            count: lost.count,
            bytes: lost.reduce(0) { $0 + $1.blobBytes }
        )
    }

    /// Answers whether that changed anything.
    @discardableResult
    func setFavorite(_ id: UUID, _ isFavorite: Bool) throws -> Bool {
        try change { $0.setFavorite(id, isFavorite) }
    }

    /// Takes an item out of the list at once; `undoDelete` brings it
    /// back until `forgetDeleted` erases its files. Answers the item,
    /// nil where the list no longer holds it.
    @discardableResult
    func delete(_ id: UUID) throws -> ClipboardItem? {
        guard let opened else { throw NotOpen() }
        guard let item = opened.index[id] else { return nil }
        deleted.append(item)
        do {
            try change { $0.remove([id]) }
            return item
        } catch {
            deleted.removeLast()
            throw error
        }
    }

    /// Brings the last deleted item back as it was, and answers its
    /// id. Where the same content was copied again meanwhile, that
    /// item stays and takes over the favorite, and the formatting
    /// where it has none.
    func undoDelete() throws -> UUID? {
        guard let opened else { throw NotOpen() }
        guard let item = deleted.last else { return nil }
        let twin = opened.index.identical(
            kind: item.kind,
            digest: item.digest
        )
        try change {
            if let twin {
                $0.setFavorite(twin.id, twin.isFavorite || item.isFavorite)
                $0.addFormatting(item.formattingBlobs, to: twin.id)
            } else {
                $0.insert(item)
            }
        }
        deleted.removeLast()
        let kept = self.opened?.index.blobNames ?? []
        erase(Set(item.blobs.map(\.name)).subtracting(kept))
        return twin?.id ?? item.id
    }

    /// Erases the files of what was deleted; no undo from here.
    func forgetDeleted() {
        guard !deleted.isEmpty else { return }
        erase(ClipboardIndex(items: deleted).blobNames)
        deleted = []
    }

    /// What `clear` would remove, for its sheet to name.
    func tally(
        _ dates: ClosedRange<Date>,
        includingFavorites: Bool
    ) throws -> ClipboardTally {
        guard let opened else { throw NotOpen() }
        let found = opened.index.matching(
            dates,
            includingFavorites: includingFavorites
        )
        return ClipboardTally(
            count: found.count,
            bytes: found.reduce(0) { $0 + $1.blobBytes }
        )
    }

    /// False where nothing was in those dates. Throws `Incomplete`
    /// where some of it is still on the disk.
    @discardableResult
    func clear(
        _ dates: ClosedRange<Date>,
        includingFavorites: Bool
    ) throws -> Bool {
        guard var next = opened?.index else { throw NotOpen() }
        let found = next.matching(
            dates,
            includingFavorites: includingFavorites
        )
        next.remove(Set(found.map(\.id)))
        // Nobody clears a history to keep what they just deleted.
        return try commitDeleting(next, forgetting: true)
    }

    @discardableResult
    private func change(
        _ edit: (inout ClipboardIndex) throws -> Void
    ) throws -> Bool {
        guard var next = opened?.index else { throw NotOpen() }
        try edit(&next)
        return try commit(next)
    }
}
