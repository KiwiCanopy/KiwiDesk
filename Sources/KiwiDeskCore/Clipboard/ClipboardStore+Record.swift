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
    /// Formatting never costs the text: a copy that finds no room or
    /// cannot be written is tried again without it.
    func record(_ copy: ClipboardCopy, settings: ClipboardSettings) -> Outcome
    {
        let outcome = keep(copy, settings: settings)
        switch outcome {
        case .refused, .failed:
            guard !copy.formatting.isEmpty else { return outcome }
            return keep(copy.formatted([]), settings: settings)
        case .recorded, .closed: return outcome
        }
    }

    private func keep(
        _ copy: ClipboardCopy,
        settings: ClipboardSettings
    ) -> Outcome {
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
            // A twin that lost a file, or is formatted another way,
            // gives way to this copy and hands it its id, so a
            // selection or a pick on its way still finds it.
            var item = Self.item(for: copy, id: twin?.id ?? UUID())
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

    /// The newest item, where `copy` only extends or trims it.
    private func replaced(
        by copy: ClipboardCopy,
        in index: ClipboardIndex,
        settings: ClipboardSettings
    ) -> ClipboardItem? {
        guard case .text(let new, _) = copy.content,
            let newest = index.mergeable(
                at: copy.date,
                within: settings.mergeWithin
            ),
            let old = try? text(of: newest.id),
            ClipboardCopy.extendsOrTrims(old, new)
        else { return nil }
        return newest
    }

    private static func item(
        for copy: ClipboardCopy,
        id: UUID
    ) -> ClipboardItem {
        ClipboardItem(
            id: id,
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

    func evict(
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
    /// Answers whether anything changed.
    @discardableResult
    func commit(_ next: ClipboardIndex) throws -> Bool {
        guard let (seal, index) = opened else { throw NotOpen() }
        guard next != index else { return false }
        try write(next, seal: seal)
        opened = (seal, next)
        vault.deleteBlobs(
            index.blobNames.subtracting(next.blobNames)
                .subtracting(ClipboardIndex(items: deleted).blobNames)
        )
        return true
    }
}
