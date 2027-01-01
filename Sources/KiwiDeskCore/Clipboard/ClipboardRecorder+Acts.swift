import Foundation

public enum ClipboardUndoOutcome: Equatable, Sendable {
    case restored(UUID)
    case nothingToUndo
    /// The history is closed, or the change was not written; the
    /// deleted item can still be brought back.
    case failed
}

/// KiwiHub's side opening and closing, and what the user does to a
/// kept item (#4167). Every change goes through here, so `onChange`
/// speaks for all of them.
extension ClipboardRecorder {
    // MARK: The side

    func enter() {
        sessions += 1
        session = sessions
    }

    /// Over at once for the caller; the task erases what was deleted
    /// and lets go of the texts read for a search.
    func leave() {
        guard let left = session else { return }
        session = nil
        let (store, search) = (store, search)
        closing = Task {
            // First, since the store may wait on a keychain prompt.
            await search.drop(through: left)
            await store.forgetDeleted()
        }
    }

    /// The items `query` finds, nil where the side closed, the
    /// history is not open or the task was cancelled.
    func find(
        _ query: String,
        appNames: [String: String],
        onPart: @Sendable ([ClipboardMatch]) async -> Void
    ) async -> [ClipboardMatch]? {
        guard let session else { return nil }
        let found = try? await search.matches(
            query,
            in: store.items,
            appNames: appNames,
            store: store,
            session: session,
            onPart: { part in
                // As the answer below: none for a side that closed.
                guard await self.session == session else { return }
                await onPart(part)
            }
        )
        return session == self.session ? found : nil
    }

    // MARK: Acts

    /// False where nothing changed: the item is gone, or was so.
    func setFavorite(_ id: UUID, _ isFavorite: Bool) async -> Bool {
        let store = store
        let done = await change({ try await store.setFavorite(id, isFavorite) }
        ) { $0 }
        if done == true, !isFavorite { judgeRoomAgain() }
        return done ?? false
    }

    /// False where nothing was deleted.
    func delete(_ id: UUID) async -> Bool {
        // The side before this one erases its own deletes alone.
        await closing?.value
        let store = store
        let gone = await change({ try await store.delete(id) }) { $0 != nil }
        // No side is open to undo it from.
        if session == nil { await store.forgetDeleted() }
        guard case .some(.some(let item)) = gone else { return false }
        // Any other item makes no room: a copy may evict those.
        if item.isFavorite { judgeRoomAgain() }
        return true
    }

    func undoDelete() async -> ClipboardUndoOutcome {
        let store = store
        switch await change({ try await store.undoDelete() }, { $0 != nil }) {
        case .some(.some(let id)): return .restored(id)
        case .some(.none): return .nothingToUndo
        case .none: return .failed
        }
    }

    /// What clearing `scope` would remove, nil where the history
    /// cannot be read, never a count of zero.
    func tally(
        _ scope: ClipboardClearScope,
        includingFavorites: Bool
    ) async -> ClipboardTally? {
        try? await store.tally(
            scope.dates,
            includingFavorites: includingFavorites
        )
    }

    /// False where the history is closed or some of it is still on
    /// the disk.
    func clear(
        _ scope: ClipboardClearScope,
        includingFavorites: Bool
    ) async -> Bool {
        await startClear(scope, includingFavorites: includingFavorites)
            .value
    }

    /// `clear`, for a command that answers before it is done.
    @discardableResult
    func startClear(
        _ scope: ClipboardClearScope,
        includingFavorites: Bool
    ) -> Task<Bool, Never> {
        if scope.dates.contains(machine.now()) { dropWaitingCopy() }
        clears += 1
        lastClear = .running
        let (store, clear) = (store, clears)
        return Task {
            let done = await change({
                try await store.clear(
                    scope.dates,
                    includingFavorites: includingFavorites
                )
            }) { $0 }
            if done == true, includingFavorites { judgeRoomAgain() }
            if clear == clears { lastClear = done == nil ? .failed : .done }
            return done != nil
        }
    }

    /// Drops a copy made but not recorded yet (#4354). It takes the
    /// change count as a tick does and never resets the watch, whose
    /// next tick would then drop a copy made after this. The caller's
    /// range is judged at now, not at the tick that saw the copy, so
    /// a clear just past midnight can miss by one read.
    private func dropWaitingCopy() {
        guard timer != nil else { return }
        // Refused reads leave the watch reset, for the first tick
        // after them to take the count.
        if status == .recording {
            _ = watch.change(at: sighting(), skipping: settings.skipApps)
        }
        turn.cancel()
        capture = nil
    }

    /// Whether the history may be open. Settings that do not read
    /// leave an open one open.
    var mayClear: Bool {
        switch status {
        case .recording, .unavailable(.readsDenied),
            .unavailable(.settings):
            true
        case .off, .opening, .unavailable(.store), .unavailable(.config):
            false
        }
    }

    /// Whether `item` is older than the user keeps items, so that a
    /// cleanup takes it once it is no favorite.
    func isPastLimit(_ item: ClipboardItem) -> Bool {
        item.isExpired(
            now: machine.now(),
            after: settings.removeAfter.interval
        )
    }

    func favoritesFill(_ limit: Int?) async -> Bool {
        (try? await store.favoritesFill(limit)) ?? false
    }

    /// Room was made; the next copy says whether it is enough.
    private func judgeRoomAgain() {
        if refusal == .favoritesFillLimit { refusal = nil }
    }

    /// nil where the history is closed or the change was not written
    /// whole.
    private func change<T: Sendable>(
        _ act: () async throws -> T,
        _ changed: (T) -> Bool
    ) async -> T? {
        do {
            let answer = try await act()
            if changed(answer) { onChange() }
            return answer
        } catch is ClipboardStore.NotOpen {
            return nil
        } catch {
            let left = error as? ClipboardStore.Incomplete
            if left?.changed == true { onChange() }
            noteFailure("a change could not be written")
            return nil
        }
    }
}
