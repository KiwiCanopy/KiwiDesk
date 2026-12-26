import AppKit
import KiwiDeskCore

/// KiwiHub's Clipboard side (#4167): opening and closing it, reading
/// the history and searching it. Every answer comes later, and one
/// for a side, a list or a query that has gone is dropped.
extension JumpModel {
    func enterClipboard() {
        clipboardTasks.end()
        clipboard = ClipboardSide(
            target: clipboardDoors.enter(),
            recording: clipboardDoors.recording(),
            pastes: clipboardDoors.pastes()
        )
        readClipboard()
    }

    /// Another side took its place.
    func leaveClipboard() {
        guard clipboard != nil else { return }
        closeClipboard()
        clipboard = nil
    }

    /// KiwiHub closes: Core lets the side go at once, and its rows
    /// stay for the fade alone (`dropClipboard`).
    func closeClipboard() {
        guard clipboard != nil else { return }
        clipboardTasks.end()
        clipboardDoors.leave()
    }

    /// The panel is off the screen: no copied text outlives it.
    func dropClipboard() { clipboard = nil }

    /// The history or its recording changed.
    func clipboardChanged() {
        guard let side = clipboard, !leaving else { return }
        let recording = clipboardDoors.recording()
        // Core ended the side with its recording, and with it what
        // ⌘Z could bring back; the side enters again at once.
        if recording == .stopped, side.recording != .stopped {
            enterClipboard()
            clipboard?.query = side.query
            clipboard?.filters = side.filters
            return
        }
        clipboard?.recording = recording
        clipboard?.pastes = clipboardDoors.pastes()
        onResultsChange()
        readClipboard()
    }

    /// Reads the history again, the query and the selection kept. The
    /// new items show at once, by what the query found so far, and are
    /// then searched: a deleted one never waits for a long search.
    func readClipboard() {
        clipboardTasks.read?.cancel()
        clipboardTasks.read = Task { [weak self] in
            guard let doors = self?.clipboardDoors else { return }
            let reading = await doors.read()
            guard !Task.isCancelled, let self, clipboard != nil else {
                return
            }
            switch reading {
            case .items(let items):
                nameApps(of: items)
                put(items)
                searchClipboard(afterRead: true)
                runWaitingPick()
            // Opening, or closed: the next change reads again.
            case .unavailable(.notOpen):
                clipboardTasks.search?.cancel()
                clipboard?.content = .loading
            case .unavailable(let reason):
                // Its nil would read, and say this, once more.
                clipboardTasks.search?.cancel()
                clipboard?.content = .unavailable(reason)
                onAnnounce(ClipboardText.unavailable(reason))
            }
            onResultsChange()
        }
    }

    private func put(_ items: [ClipboardItem]) {
        guard let side = clipboard else { return }
        let now = clipboardDoors.now()
        guard var list = side.list else {
            // Typed ahead of it, the list waits for its first rows.
            clipboard?.list = ClipboardListState(
                items: items,
                matches: side.isQueryBlank ? nil : [],
                filters: side.filters,
                now: now,
                calendar: clipboardDoors.calendar()
            )
            clipboard?.answer = side.isQueryBlank ? .whole : .awaited
            return
        }
        list.refresh(items: items, now: now)
        clipboard?.list = list
        selectRestored(isLast: side.isQueryBlank)
        let kept = Set(items.map(\.id))
        clipboard?.thumbnails = side.thumbnails.filter {
            kept.contains($0.key)
        }
        // One brought back is asked for again.
        clipboard?.askedThumbnails.formIntersection(kept)
    }

    private func nameApps(of items: [ClipboardItem]) {
        for id in Set(items.compactMap(\.sourceApp))
        where clipboard?.appNames[id] == nil {
            clipboard?.appNames[id] = clipboardDoors.appName(id)
        }
    }

    // MARK: Chips and what is spoken

    func filterClipboard(_ change: (inout ClipboardFilters) -> Void) {
        guard var filters = clipboard?.filters else { return }
        change(&filters)
        guard filters != clipboard?.filters else { return }
        endClipboardNotice()
        clipboard?.filters = filters
        // Both were meant for the list as it was.
        clipboard?.waitingPick = nil
        clipboard?.selecting = nil
        guard var list = clipboard?.list else { return }
        restPointer()
        list.show(
            matches: list.matches.map { Array($0.values) },
            filters: filters
        )
        clipboard?.list = list
        onResultsChange()
        onAnnounce(ClipboardText.spoken(filters))
    }

    /// What VoiceOver hears as the rows change.
    var clipboardSpoken: String {
        guard let list = clipboard?.list else { return "" }
        guard let row = list.selected else {
            return ClipboardText.emptyList(list)
        }
        guard list.matches != nil else { return clipboardSpoken(row) }
        return L("jump.ax.results", "Results: %1$d", list.rows.count)
    }

    func clipboardSpoken(_ row: ClipboardListState.Row) -> String {
        ClipboardText.spoken(
            row,
            app: row.item.sourceApp.flatMap { clipboard?.appNames[$0] }
        )
    }

    /// Runs `act`, and `then` with its answer while the side is
    /// still in the opening that asked.
    func askClipboard<Answer>(
        _ act: @escaping @MainActor (ClipboardDoors) async -> Answer,
        then: @escaping @MainActor (JumpModel, Answer) -> Void
    ) {
        guard let opening = clipboard?.opening else { return }
        let doors = clipboardDoors
        Task { [weak self] in
            let answer = await act(doors)
            guard let self, clipboard?.opening == opening, !leaving
            else { return }
            then(self, answer)
        }
    }

    /// Reads an image's thumbnail as its row first shows.
    func loadThumbnail(_ id: UUID) {
        guard clipboard?.askedThumbnails.insert(id).inserted == true else {
            return
        }
        askClipboard {
            await $0.thumbnail(id)
        } then: {
            $0.clipboard?.thumbnails[id] = $1
        }
    }
}

/// The side's reads under way, all dropped with it.
struct ClipboardTasks {
    var read: Task<Void, Never>?
    var search: Task<Void, Never>?

    mutating func end() {
        read?.cancel()
        search?.cancel()
        self = ClipboardTasks()
    }
}
