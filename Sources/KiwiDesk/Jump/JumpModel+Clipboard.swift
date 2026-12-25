import AppKit
import KiwiDeskCore

/// KiwiHub's Clipboard side (#4167): opening and closing it, reading
/// the history and searching it. Every answer comes later, and one
/// for a side, a list or a query that has gone is dropped.
extension JumpModel {
    func enterClipboard() {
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
        // Core ended the side with its recording; it takes a new one.
        if side.recording == .stopped, recording != .stopped {
            return enterClipboard()
        }
        clipboard?.recording = recording
        clipboard?.pastes = clipboardDoors.pastes()
        onResultsChange()
        readClipboard()
    }

    /// Reads the history again, the query and the selection kept.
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
                let query = clipboard?.query ?? ""
                let names = clipboard?.appNames ?? [:]
                var matches: [ClipboardMatch]?
                if !query.isBlank {
                    matches = await doors.search(query, names)
                    guard !Task.isCancelled, clipboard?.query == query
                    else { return }
                    // The history closed meanwhile, which is not a
                    // search that found nothing.
                    guard matches != nil else { return }
                }
                put(items, matches: matches)
                runWaitingPick()
            // Opening, or closed: the next change reads again.
            case .unavailable(.notOpen):
                clipboard?.content = .loading
            case .unavailable(let reason):
                clipboard?.content = .unavailable(reason)
                onAnnounce(ClipboardText.unavailable(reason))
            }
            onResultsChange()
        }
    }

    private func put(_ items: [ClipboardItem], matches: [ClipboardMatch]?) {
        guard let side = clipboard else { return }
        let now = clipboardDoors.now()
        guard var list = side.list else {
            clipboard?.list = ClipboardListState(
                items: items,
                matches: matches,
                filters: side.filters,
                now: now
            )
            return
        }
        list.refresh(items: items, matches: matches, now: now)
        if let id = side.selecting {
            list.select(id)
            clipboard?.selecting = nil
        }
        clipboard?.list = list
        let kept = Set(items.map(\.id))
        clipboard?.thumbnails = side.thumbnails.filter {
            kept.contains($0.key)
        }
    }

    private func nameApps(of items: [ClipboardItem]) {
        for id in Set(items.compactMap(\.sourceApp))
        where clipboard?.appNames[id] == nil {
            clipboard?.appNames[id] = clipboardDoors.appName(id)
        }
    }

    // MARK: Query and chips

    /// The rows stay as they are until the answer is here, and a pick
    /// waits for it: the top row of the last query is not this one's.
    func setClipboardQuery(_ query: String) {
        guard clipboard != nil else { return }
        clipboardTasks.search?.cancel()
        clipboard?.query = query
        clipboard?.waitingPick = nil
        clipboard?.undoes = false
        guard !query.isBlank else {
            clipboard?.isSearching = false
            return showClipboard(matches: nil)
        }
        // A list still loading searches with its first read.
        guard clipboard?.list != nil else { return readClipboard() }
        clipboard?.isSearching = true
        let names = clipboard?.appNames ?? [:]
        clipboardTasks.search = Task { [weak self] in
            let found = await self?.clipboardDoors.search(query, names)
            guard !Task.isCancelled, let self, clipboard != nil else {
                return
            }
            clipboard?.isSearching = false
            guard let found else { return readClipboard() }
            showClipboard(matches: found)
            runWaitingPick()
        }
    }

    private func runWaitingPick() {
        guard let side = clipboard, !side.isWaiting,
            let press = side.waitingPick
        else { return }
        clipboard?.waitingPick = nil
        pickClipboard(press)
    }

    private func showClipboard(matches: [ClipboardMatch]?) {
        guard let side = clipboard, var list = side.list else { return }
        restPointer()
        list.show(matches: matches, filters: side.filters)
        clipboard?.list = list
        onResultsChange()
        onAnnounce(clipboardSpoken)
    }

    func filterClipboard(_ change: (inout ClipboardFilters) -> Void) {
        guard var filters = clipboard?.filters else { return }
        change(&filters)
        guard filters != clipboard?.filters else { return }
        clipboard?.filters = filters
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

    /// Reads an image's thumbnail as its row first shows.
    func loadThumbnail(_ id: UUID) {
        guard clipboard?.askedThumbnails.insert(id).inserted == true else {
            return
        }
        Task { [weak self] in
            let image = await self?.clipboardDoors.thumbnail(id)
            self?.clipboard?.thumbnails[id] = image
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

extension String {
    fileprivate var isBlank: Bool { allSatisfy(\.isWhitespace) }
}
