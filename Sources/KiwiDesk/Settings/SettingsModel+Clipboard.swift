import Foundation
import KiwiDeskCore

/// The history as its page switches, changes and clears it (#4167):
/// at once, never through the draft, and whoever owns the config.
extension SettingsModel {
    /// Core's one change slot, which every copy fires too.
    func clipboardChanged() {
        guard clipboard.isShown else { return }
        refreshClipboard()
    }

    func showClipboardPage() {
        clipboard.isMounted = true
        clipboard.isShown = true
        clipboard.failure = nil
        refreshClipboard()
    }

    func hideClipboardPage() {
        clipboard.isMounted = false
        closeClipboardPage()
    }

    /// The window closed over the page, which stays drawn and says
    /// nothing as it comes back (`reopenClipboardPage`).
    func closeClipboardPage() {
        clipboard.isShown = false
        dropClipboardQuestion()
    }

    func reopenClipboardPage() {
        if clipboard.isMounted { showClipboardPage() }
    }

    /// The window or the page closed: a question, counted or still
    /// counting, never greets a later visit.
    private func dropClipboardQuestion() {
        clipboard.ask += 1
        clipboard.isAsking = false
        clipboard.question = nil
        clipboard.failure = nil
    }

    /// Count again, and drop a question a switch
    /// from elsewhere has answered.
    @discardableResult
    func refreshClipboard() -> Task<Void, Never> {
        clipboard.look += 1
        let look = clipboard.look
        clipboard.problem = core.clipboardSettingsProblem
        clipboard.owesDelete = core.owesClipboardDelete
        clipboard.knowsSettings = core.knowsClipboardSettings
        if !core.isClipboardOn, clipboard.question != nil {
            clipboard.question = nil
        }
        return Task {
            let held = await clipboardTally(favorites: true)
            var reason: ClipboardReading.Reason?
            if core.clipboardRecording == .unavailable,
                case .unavailable(let why) = await core.clipboardReading()
            {
                reason = why
            }
            guard look == clipboard.look else { return }
            clipboard.stored = held.map { .holds($0) } ?? .unreadable
            clipboard.reason = reason
        }
    }

    private func clipboardTally(favorites: Bool) async -> ClipboardTally? {
        await core.tallyClipboard(
            core.clipboardClearScope(.all),
            includingFavorites: favorites
        )
    }

    // MARK: The switch

    /// The Clipboard row's tick: on at once, off only after the
    /// question.
    @discardableResult
    func switchClipboard(on: Bool) -> Task<Void, Never>? {
        guard on != core.isClipboardOn else { return nil }
        guard on else { return askToTurnOffClipboard() }
        run(or: .turnOn) { () throws(ClipboardSettingsFailure) in
            try core.turnOnClipboard()
        }
        return nil
    }

    private func askToTurnOffClipboard() -> Task<Void, Never>? {
        askClipboard {
            let held = await self.clipboardTally(favorites: true)
            let others = await self.clipboardTally(favorites: false)
            return .turnOff(
                held: held,
                favorites: (held?.count ?? 0) - (others?.count ?? 0)
            )
        }
    }

    /// The delete a failed one left owing; the user has said yes.
    func finishClipboardDelete() {
        guard core.owesClipboardDelete else { return }
        turnOffClipboard()
    }

    private func turnOffClipboard() {
        run(or: .turnOff) { () throws(ClipboardSettingsFailure) in
            try core.turnOffClipboard()
        }
    }

    // MARK: The settings

    /// A pick in the card: at once, save where items would go.
    @discardableResult
    func pickClipboard(
        _ change: ClipboardSettingChange
    ) -> Task<Void, Never>? {
        guard change.isStricter(than: core.clipboardSettings) else {
            guard let next = core.clipboardFileMoved(with: change) else {
                store(change)
                return nil
            }
            return askClipboard {
                let going = await self.core.previewClipboard(change)
                guard let going, going.count > 0 else {
                    self.store(change)
                    return nil
                }
                return .fileMoved(change, next: next, going: going)
            }
        }
        return askClipboard {
            let going = await self.core.previewClipboard(change)
            if going?.count == 0 {
                self.store(change)
                return nil
            }
            var fills = false
            if case .historyLimit(let limit) = change {
                fills = await self.core.clipboardFavoritesFill(
                    megabytes: limit
                )
            }
            return .change(change, going: going, favoritesFill: fills)
        }
    }

    private func store(_ change: ClipboardSettingChange) {
        run(or: .change) { () throws(ClipboardSettingsFailure) in
            try core.changeClipboard(change)
        }
    }

    /// Always asks: the settings change too, not only the items.
    func askForClipboardDefaults() {
        clipboard.question = .defaults(core.clipboardSettings)
    }

    /// Writes back the settings a damaged file lost, unasked only
    /// where this run has read them: the defaults could delete.
    func saveClipboardSettingsAgain() {
        guard core.knowsClipboardSettings else {
            return askForClipboardDefaults()
        }
        useStoredClipboardSettings()
    }

    private func useStoredClipboardSettings() {
        run(or: .defaults) { () throws(ClipboardSettingsFailure) in
            try core.turnOnClipboardWithDefaults()
        }
    }

    /// "Try Again": an act of the user, so the keychain may ask.
    func retryClipboard() {
        Task { await core.retryClipboard() }
    }

    // MARK: The questions

    /// Counts, then asks. One at a time, and none for a history that
    /// went off meanwhile.
    private func askClipboard(
        _ facts: @escaping @MainActor () async -> ClipboardQuestion?
    ) -> Task<Void, Never>? {
        guard !clipboard.isAsking else { return nil }
        clipboard.isAsking = true
        let ask = clipboard.ask
        return Task {
            let question = await facts()
            guard ask == clipboard.ask else { return }
            clipboard.isAsking = false
            guard core.isClipboardOn else { return }
            clipboard.question = question
        }
    }

    func answerClipboard(_ question: ClipboardQuestion) {
        clipboard.question = nil
        switch question {
        case .turnOff: turnOffClipboard()
        case .change(let picked, _, _), .fileMoved(let picked, _, _):
            store(picked)
        case .defaults: useStoredClipboardSettings()
        }
    }

    private func run(
        or failure: ClipboardPageFailure,
        _ act: () throws(ClipboardSettingsFailure) -> Void
    ) {
        do {
            try act()
            clipboard.failure = nil
        } catch .notNeeded {
            // The file reads again. This opens a history that waited
            // for it; one still open follows at its next change.
            clipboard.failure = nil
            retryClipboard()
        } catch {
            clipboard.failure = failure
        }
        refreshClipboard()
    }

    // MARK: Clear History…

    var clipboardClearDoors: ClipboardClearDoors {
        let core = core
        return ClipboardClearDoors(
            scope: { core.clipboardClearScope($0) },
            tally: {
                await core.tallyClipboard($0, includingFavorites: $1)
            },
            clear: {
                await core.clearClipboard($0, includingFavorites: $1)
            }
        )
    }

    /// The sheet's request, From starting at the oldest item's day.
    func clipboardClearRequest() async -> ClipboardClearRequest? {
        guard case .items(let items) = await core.clipboardReading(),
            !items.isEmpty
        else { return nil }
        let today = Date()
        let oldest = items.map(\.date).min() ?? today
        return ClipboardClearRequest(from: min(oldest, today), to: today)
    }
}
