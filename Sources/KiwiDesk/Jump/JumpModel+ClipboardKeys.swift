import AppKit
import KiwiDeskCore

/// What the Clipboard side's keys and clicks do (#4167).
extension JumpModel {
    func handleClipboard(_ key: JumpKey, repeated: Bool) {
        guard let side = clipboard else { return }
        endClipboardNotice()
        switch key {
        case .step(let delta):
            moveClipboard { $0.step(delta, wrap: !repeated) }
        case .page(let direction):
            moveClipboard { $0.step(direction * rowCap, wrap: false) }
        case .side(let delta):
            filterClipboard { $0.stepKind(delta, wrap: !repeated) }
        case .clipboard(let key):
            handle(key, repeated: repeated)
        case .escape:
            if side.query.isEmpty, !side.filters.isOn {
                onClose()
            } else {
                clipboard?.filters = ClipboardFilters()
                setClipboardQuery("")
            }
        case .dead:
            onDeadKey()
        case .pick, .swapHere, .quick, .quickSwap, .keep, .settings,
            .stepScope, .swallow, .openSpace, .leaveSpace, .pickUp,
            .follow, .newWindow, .act, .stepLineup:
            break
        }
    }

    /// A held ⌘⌫ would empty the list, and a held ⌘D or ↩ do its
    /// work twice.
    private func handle(_ key: ClipboardKey, repeated: Bool) {
        if case .span(let delta) = key {
            return filterClipboard { $0.stepSpan(delta, wrap: !repeated) }
        }
        guard !repeated else { return }
        switch key {
        case .pick(let press):
            if clipboard?.retries == true { return retryClipboard() }
            if clipboard?.isWaiting == true {
                clipboard?.waitingPick = press
            } else {
                pickClipboard(press)
            }
        case .quick(let place, let plain):
            // The numbers name the rows on screen, search or not.
            guard let rows = clipboard?.list?.rows,
                rows.indices.contains(place)
            else { return }
            pickClipboard(rows[place].id, ClipboardPress(plain: plain))
        case .delete, .favorite:
            // The row on screen is the last query's, not this one's.
            guard clipboard?.isWaiting == false else { return onDeadKey() }
            key == .delete ? deleteClipboard() : favoriteClipboard()
        case .undo: undoClipboard()
        case .span: break
        }
    }

    private func moveClipboard(
        _ move: (inout ClipboardListState) -> Void
    ) {
        guard var list = clipboard?.list else { return }
        clipboard?.selecting = nil
        let before = list.selectedID
        move(&list)
        guard list.selectedID != before else { return }
        clipboard?.list = list
        if let row = list.selected { onAnnounce(clipboardSpoken(row)) }
    }

    // MARK: Pick

    func pickClipboard(_ press: ClipboardPress) {
        guard let id = clipboard?.list?.selectedID else { return }
        pickClipboard(id, press)
    }

    /// Without the Accessibility grant a paste copies, as its hint
    /// says.
    func pickClipboard(_ id: UUID, _ press: ClipboardPress) {
        guard !leaving, let side = clipboard, !side.isPicking else {
            return
        }
        var press = press
        if !side.pastes { press.copies = true }
        clipboard?.isPicking = true
        let hold = clipboardDoors.clickHold()
        askClipboard { [press] in
            await $0.pick(id, press, hold)
        } then: { model, kept in
            model.clipboard?.isPicking = false
            guard let kept else { return }
            model.say(kept)
            if kept == .gone { model.readClipboard() }
        }
    }

    /// A click selects the row, then does what ↩ does on it (#2365).
    func clickClipboard(_ id: UUID, modifiers: NSEvent.ModifierFlags) {
        guard clipboard != nil else { return }
        endClipboardNotice()
        clipboard?.selecting = nil
        clipboard?.list?.select(id)
        guard
            case .clipboard(.pick(let press)) = JumpKey.clipboard(
                JumpKey.returnKey,
                modifiers.intersection(
                    [.shift, .command, .option, .control]
                )
            )
        else { return }
        pickClipboard(id, press)
    }

    // MARK: Favorite and delete

    func favoriteClipboard(_ id: UUID? = nil) {
        guard let list = clipboard?.list,
            let id = id ?? list.selectedID,
            let item = list.items.first(where: { $0.id == id })
        else { return }
        endClipboardNotice()
        let favorite = !item.isFavorite
        askClipboard {
            await $0.setFavorite(id, favorite)
        } then: { model, done in
            guard done else { return }
            if !favorite, model.clipboardDoors.isPastLimit(item) {
                model.say(.expiring)
            } else {
                model.onAnnounce(ClipboardText.favored(favorite))
            }
        }
    }

    func deleteClipboard(_ id: UUID? = nil) {
        guard let id = id ?? clipboard?.list?.selectedID else { return }
        endClipboardNotice()
        let query = clipboard?.query
        askClipboard {
            await $0.delete(id)
        } then: { model, done in
            // Typed meanwhile: ⌘Z is the field's again.
            guard done, model.clipboard?.query == query else { return }
            model.clipboard?.undoes = true
            model.say(.deleted)
        }
    }

    private func undoClipboard() {
        let query = clipboard?.query
        askClipboard {
            await $0.undo()
        } then: { model, outcome in
            switch outcome {
            case .restored(let id):
                // Typed meanwhile: the list starts at its first row.
                if model.clipboard?.query == query {
                    model.clipboard?.selecting = id
                }
                model.readClipboard()
                model.onAnnounce(ClipboardText.restored)
            case .nothingToUndo:
                model.clipboard?.undoes = false
                model.onDeadKey()
            case .failed:
                model.onDeadKey()
            }
        }
    }

    /// "Try Again": the one ask that may bring up a keychain prompt.
    func retryClipboard() {
        guard clipboard?.retries == true else { return }
        Task { [weak self] in
            await self?.clipboardDoors.retry()
            self?.clipboardChanged()
        }
    }

    // MARK: Notice

    private func say(_ notice: ClipboardSide.Notice) {
        clipboard?.notice = notice
        onAnnounce(ClipboardText.notice(notice))
    }

    func endClipboardNotice() {
        if clipboard?.notice != nil { clipboard?.notice = nil }
    }
}
