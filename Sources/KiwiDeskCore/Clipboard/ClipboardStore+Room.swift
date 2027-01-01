import Foundation

/// Deleting on a full disk (#4355), where the list cannot be written
/// before the files go, and what such a delete still owes.
extension ClipboardStore {
    /// What should be gone is not, or the stored list still names it.
    /// The same call again finishes the rest. `changed` says whether
    /// the list is another one now.
    struct Incomplete: Error, Equatable { let changed: Bool }

    /// Stores `next` for a caller that deletes for good; throws
    /// `Incomplete` where something of it stays. `forgetting` takes
    /// what an undo could bring back along.
    func commitDeleting(
        _ next: ClipboardIndex,
        forgetting: Bool
    ) throws -> Bool {
        guard let (seal, index) = opened else { throw NotOpen() }
        if next != index || owesIndex {
            do {
                try store(next)
            } catch let error where OutOfSpace.caused(error) {
                try storeMakingRoom(
                    next,
                    over: index,
                    seal: seal,
                    forgetting: forgetting
                )
            }
        }
        if forgetting { forgetDeleted() }
        if !leftovers.isEmpty { erase([]) }
        guard leftovers.isEmpty else {
            throw Incomplete(changed: next != index)
        }
        return next != index
    }

    /// The files first, then the list: only after an out-of-space
    /// error, since an undo or a crash between the two loses them.
    private func storeMakingRoom(
        _ next: ClipboardIndex,
        over index: ClipboardIndex,
        seal: ClipboardSeal,
        forgetting: Bool
    ) throws {
        let leaving = index.blobNames.subtracting(next.blobNames)
            .subtracting(heldBlobNames)
        if next.items.isEmpty {
            // No list beside a key opens as an empty history.
            try vault.deleteIndex()
            opened = (seal, next)
            owesIndex = false
            return erase(leaving)
        }
        if forgetting { forgetDeleted() }
        erase(leaving)
        do {
            try write(next, seal: seal)
            opened = (seal, next)
            owesIndex = false
        } catch {
            // What an open would make of the list still stored.
            var shown = index
            shown.settle(
                present: index.blobNames.subtracting(leaving)
                    .union(leftovers)
            )
            leftovers.subtract(shown.blobNames)
            opened = (seal, shown)
            let changed = shown != index
            owesIndex = owesIndex || changed
            throw Incomplete(changed: changed)
        }
    }

    /// The files an undo would need.
    private var heldBlobNames: Set<String> {
        ClipboardIndex(items: deleted).blobNames
    }

    /// Stores `next` as the list, then deletes the files it no
    /// longer names; a list that fails to land leaves both as they
    /// were.
    func store(_ next: ClipboardIndex) throws {
        guard let (seal, index) = opened else { throw NotOpen() }
        try write(next, seal: seal)
        opened = (seal, next)
        owesIndex = false
        erase(
            index.blobNames.subtracting(next.blobNames)
                .subtracting(heldBlobNames)
        )
    }

    /// Deletes files no list names, and those an earlier call left.
    func erase(_ names: Set<String>) {
        leftovers = vault.deleteBlobs(names.union(leftovers))
    }
}
