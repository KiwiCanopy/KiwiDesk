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
                var query: String
                var matches: [ClipboardMatch]?
                // Typed over while it searched: once more, so these
                // items are never lost with the old query.
                repeat {
                    query = clipboard?.query ?? ""
                    matches = nil
                    if query.isBlank { break }
                    let names = clipboard?.appNames ?? [:]
                    matches = await doors.search(query, names) { _ in }
                    guard !Task.isCancelled, clipboard != nil else {
                        return
                    }
                } while clipboard?.query != query
                // The history closed meanwhile, which is not a
                // search that found nothing.
                guard query.isBlank || matches != nil else { return }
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
        // One brought back is asked for again.
        clipboard?.askedThumbnails.formIntersection(kept)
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
        endClipboardNotice()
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
            let found = await self?.clipboardDoors.search(query, names) {
                [weak self] in
                self?.showClipboard(part: $0, of: query)
            }
            guard !Task.isCancelled, let self, clipboard != nil else {
                return
            }
            let hadPart = clipboard?.isSearching == false
            clipboard?.isSearching = false
            guard let found else { return readClipboard() }
            if hadPart {
                extendClipboard(matches: found)
                onAnnounce(clipboardSpoken)
            } else {
                showClipboard(matches: found)
            }
            runWaitingPick()
        }
    }

    /// The start of a long search's answer. The rest only adds rows
    /// below, so these take a pick at once, and a selection moved
    /// meanwhile stays.
    private func showClipboard(part: [ClipboardMatch], of query: String) {
        guard !Task.isCancelled, !leaving,
            let side = clipboard, side.query == query,
            var list = side.list
        else { return }
        guard side.isSearching else { return extendClipboard(matches: part) }
        list.show(matches: part, filters: side.filters)
        // The chips may hide all of it: that is no empty answer.
        guard !list.rows.isEmpty else { return }
        restPointer()
        clipboard?.isSearching = false
        clipboard?.list = list
        onResultsChange()
        runWaitingPick()
    }

    private func extendClipboard(matches: [ClipboardMatch]) {
        guard var list = clipboard?.list else { return }
        list.refresh(items: list.items, matches: matches, now: list.now)
        clipboard?.list = list
        onResultsChange()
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
        endClipboardNotice()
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

extension String {
    fileprivate var isBlank: Bool { allSatisfy(\.isWhitespace) }
}
