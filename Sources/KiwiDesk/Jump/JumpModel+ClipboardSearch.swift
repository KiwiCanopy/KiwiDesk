import KiwiDeskCore

/// The Clipboard side's one search (#4167). Whoever needs an answer
/// starts it anew, so no two answers ever compete for the rows.
extension JumpModel {
    /// The rows stay as they are until the answer is here, and a pick
    /// waits for it: the top row of the last query is not this one's.
    func setClipboardQuery(_ query: String) {
        guard clipboard != nil else { return }
        endClipboardNotice()
        clipboard?.query = query
        clipboard?.waitingPick = nil
        clipboard?.selecting = nil
        clipboard?.undoes = false
        guard clipboard?.isQueryBlank == false else {
            searchClipboard()
            return showClipboard(matches: nil)
        }
        // A list still loading searches once it is read.
        guard clipboard?.list != nil else { return readClipboard() }
        clipboard?.answer = .awaited
        searchClipboard()
    }

    /// Searches the items for the query, in place of a search that
    /// still runs. `afterRead` breaks the circle of a history that
    /// closes between the two.
    func searchClipboard(afterRead: Bool = false) {
        clipboardTasks.search?.cancel()
        guard let side = clipboard else { return }
        let number = side.searches + 1
        clipboard?.searches = number
        guard !side.isQueryBlank else {
            clipboard?.answer = .whole
            return
        }
        let (query, names) = (side.query, side.appNames)
        clipboardTasks.search = Task { [weak self] in
            let found = await self?.clipboardDoors.search(query, names) {
                [weak self] in
                self?.showClipboard(part: $0, of: number)
            }
            guard let self, isCurrent(number) else { return }
            guard let found else {
                if !afterRead { readClipboard() }
                return
            }
            finishClipboard(found)
        }
    }

    private func isCurrent(_ search: Int) -> Bool {
        !Task.isCancelled && !leaving && clipboard?.searches == search
    }

    /// The start of a long search's answer. The rest only adds rows
    /// below, so these take a pick at once, and a selection moved
    /// meanwhile stays.
    private func showClipboard(part: [ClipboardMatch], of search: Int) {
        guard isCurrent(search), let side = clipboard, var list = side.list
        else { return }
        if side.answer == .awaited {
            list.show(matches: part, filters: side.filters)
            // The chips may hide all of it: that is no answer yet.
            guard !list.rows.isEmpty else { return }
            restPointer()
            clipboard?.answer = .partial
        } else {
            list.add(matches: part)
        }
        clipboard?.list = list
        selectRestored(isLast: false)
        onResultsChange()
        runWaitingPick()
    }

    private func finishClipboard(_ found: [ClipboardMatch]) {
        guard let side = clipboard, var list = side.list else { return }
        clipboard?.answer = .whole
        if side.answer == .awaited {
            showClipboard(matches: found)
        } else {
            list.refresh(items: list.items, matches: found, now: list.now)
            clipboard?.list = list
            onResultsChange()
            // Searched again after a change, it says nothing new.
            if side.answer == .partial { onAnnounce(clipboardSpoken) }
        }
        selectRestored(isLast: true)
        runWaitingPick()
    }

    /// A new answer, from its first row on.
    private func showClipboard(matches: [ClipboardMatch]?) {
        guard let side = clipboard, var list = side.list else { return }
        restPointer()
        list.show(matches: matches, filters: side.filters)
        clipboard?.list = list
        onResultsChange()
        onAnnounce(clipboardSpoken)
    }

    /// Selects the item ⌘Z brought back, once a row shows it.
    /// `isLast` where no more rows are to come for it.
    func selectRestored(isLast: Bool) {
        guard let id = clipboard?.selecting else { return }
        clipboard?.list?.select(id)
        if isLast || clipboard?.list?.selectedID == id {
            clipboard?.selecting = nil
        }
    }

    func runWaitingPick() {
        guard let side = clipboard, !side.isWaiting,
            let press = side.waitingPick
        else { return }
        clipboard?.waitingPick = nil
        pickClipboard(press)
    }
}
