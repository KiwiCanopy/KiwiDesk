import Foundation

/// What the store does with a copy, and what it keeps (#4167).
extension ClipboardStore {
    enum Outcome: Equatable {
        case recorded
        /// The store is closed or unavailable.
        case closed
        case refused(ClipboardIndex.Refusal)
        /// The files could not be written; the list is as before.
        case failed
    }

    /// Keeps `copy`, evicting what the size limit asks. Call it only
    /// with the user's settings in force: what it evicts is gone.
    func record(_ copy: ClipboardCopy, settings: ClipboardSettings) -> Outcome
    {
        guard let (seal, index) = opened else { return .closed }
        var next = index
        let twin = index.identical(kind: copy.kind, digest: copy.digest)
        if let merged = replaced(by: copy, in: index, settings: settings),
            merged.id != twin?.id
        {
            next.remove([merged.id])
        }
        do {
            if let twin, isWhole(twin, beside: copy) {
                next.recopy(
                    twin.id,
                    date: copy.date,
                    sourceApp: copy.sourceApp
                )
                // A favorite is never evicted, so it needs no place.
                try evict(
                    &next,
                    settings: settings,
                    adding: twin.isFavorite ? nil : twin.id
                )
                try commit(next)
                return .recorded
            }
            // A twin that lost a file gives way to this copy.
            var item = Self.item(for: copy)
            if let twin {
                item.isFavorite = twin.isFavorite
                next.remove([twin.id])
            }
            next.insert(item)
            // Refused before anything is written or evicted.
            try evict(&next, settings: settings, adding: item.id)
            try writeBlobs(of: item, from: copy, seal: seal)
            do {
                try commit(next)
            } catch {
                vault.deleteBlobs(Set(item.blobs.map(\.name)))
                throw error
            }
            return .recorded
        } catch let refusal as ClipboardIndex.Refusal {
            return .refused(refusal)
        } catch {
            return .failed
        }
    }

    /// Whether `twin` still holds what `copy` brings: every part of
    /// it, and an original that opens.
    private func isWhole(
        _ twin: ClipboardItem,
        beside copy: ClipboardCopy
    ) -> Bool {
        copy.parts.allSatisfy { twin.blob($0.role) != nil }
            && (copy.parts.isEmpty || (try? data(of: twin.id)) != nil)
    }

    /// The newest item, where `copy` only extends or trims it.
    private func replaced(
        by copy: ClipboardCopy,
        in index: ClipboardIndex,
        settings: ClipboardSettings
    ) -> ClipboardItem? {
        guard case .text(let new) = copy.content,
            let newest = index.mergeable(
                at: copy.date,
                within: settings.mergeWithin
            ),
            let old = try? text(of: newest.id),
            ClipboardCopy.extendsOrTrims(old, new)
        else { return nil }
        return newest
    }

    private static func item(for copy: ClipboardCopy) -> ClipboardItem {
        ClipboardItem(
            id: UUID(),
            kind: copy.kind,
            date: copy.date,
            sourceApp: copy.sourceApp,
            isFavorite: false,
            preview: copy.previewLine,
            files: copy.files,
            digest: copy.digest,
            blobs: copy.parts.map {
                ClipboardBlob(
                    name: UUID().uuidString,
                    role: $0.role,
                    type: $0.type,
                    bytes: $0.data.count + ClipboardSeal.overhead
                )
            }
        )
    }

    private func writeBlobs(
        of item: ClipboardItem,
        from copy: ClipboardCopy,
        seal: ClipboardSeal
    ) throws {
        do {
            for (blob, part) in zip(item.blobs, copy.parts) {
                try vault.writeBlob(
                    seal.seal(
                        part.data,
                        name: blob.name,
                        format: ClipboardSeal.format
                    ),
                    name: blob.name
                )
            }
        } catch {
            vault.deleteBlobs(Set(item.blobs.map(\.name)))
            throw error
        }
    }

    private func evict(
        _ index: inout ClipboardIndex,
        settings: ClipboardSettings,
        adding new: UUID? = nil
    ) throws {
        try index.evict(
            toFit: settings.historyLimitBytes,
            overhead: ClipboardSeal.overhead,
            adding: new
        )
    }

    /// Stores `next` as the list, then deletes the files it no
    /// longer names; a list that fails to land leaves both as they
    /// were.
    private func commit(_ next: ClipboardIndex) throws {
        guard let (seal, index) = opened else { throw NotOpen() }
        guard next != index else { return }
        try write(next, seal: seal)
        opened = (seal, next)
        vault.deleteBlobs(index.blobNames.subtracting(next.blobNames))
    }

    // MARK: Reading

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

    // MARK: Changing

    /// Drops what the settings no longer keep. Call it only with
    /// the user's settings in force: what it drops is gone.
    func cleanUp(now: Date, settings: ClipboardSettings) throws {
        try change {
            $0.expire(now: now, after: settings.removeAfter.interval)
            try evict(&$0, settings: settings)
        }
    }

    func setFavorite(_ id: UUID, _ isFavorite: Bool) throws {
        try change { $0.setFavorite(id, isFavorite) }
    }

    func delete(_ id: UUID) throws {
        try change { $0.remove([id]) }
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

    func clear(
        _ dates: ClosedRange<Date>,
        includingFavorites: Bool
    ) throws {
        try change {
            let found = $0.matching(
                dates,
                includingFavorites: includingFavorites
            )
            $0.remove(Set(found.map(\.id)))
        }
    }

    private func change(
        _ edit: (inout ClipboardIndex) throws -> Void
    ) throws {
        guard var next = opened?.index else { throw NotOpen() }
        try edit(&next)
        try commit(next)
    }
}
