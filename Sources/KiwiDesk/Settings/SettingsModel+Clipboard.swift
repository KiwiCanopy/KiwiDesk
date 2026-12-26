import Foundation
import KiwiDeskCore

/// What the KiwiHub page holds of the clipboard history (#4167). The
/// settings themselves are Core's alone, read live.
struct ClipboardPageState {
    enum Stored: Equatable {
        case unknown
        /// Not zero: the items are still there.
        case unreadable
        case holds(ClipboardTally)
    }

    var stored = Stored.unknown
    /// Why the settings file cannot be changed, as of the last look:
    /// the file is read once a change, not once a drawing.
    var problem: ClipboardSettingsFailure?
    /// Why the history does not open, nil where it does.
    var reason: ClipboardReading.Reason?
    var question: ClipboardQuestion?
    var failure: ClipboardPageFailure?
    /// A delete is still owed, as of the last look.
    var owesDelete = false
    /// `KiwiCore.knowsClipboardSettings`, as of the last look.
    var knowsSettings = true
    /// Whether the page is on screen; hidden, it counts nothing.
    var isShown = false
    /// A count is on its way to a question; no second one starts.
    var isAsking = false
    /// The newest ask: one the page has left never asks.
    var ask = 0
    /// The newest look: an older one still counting is dropped.
    var look = 0
}

/// The last act that did not happen, said under its own row.
enum ClipboardPageFailure: Equatable {
    case turnOn
    case turnOff
    case change
    case defaults
}

/// What the page asks before it deletes.
enum ClipboardQuestion: Equatable {
    /// `held` is nil where the history cannot be read.
    case turnOff(held: ClipboardTally?, favorites: Int)
    /// `going` is nil where the history cannot be read.
    case change(
        ClipboardSettingChange,
        going: ClipboardTally?,
        favoritesFill: Bool
    )
    /// The settings it starts with.
    case defaults(ClipboardSettings)
}

/// The history as its page switches, changes and clears it (#4167):
/// at once, never through the draft, and whoever owns the config.
extension SettingsModel {
    /// Core's one change slot, which every copy fires too.
    func clipboardChanged() {
        guard clipboard.isShown else { return }
        refreshClipboard()
    }

    func showClipboardPage() {
        clipboard.isShown = true
        clipboard.failure = nil
        refreshClipboard()
    }

    func hideClipboardPage() {
        clipboard.isShown = false
        dropClipboardQuestion()
    }

    /// The window or the page closed: a question, counted or still
    /// counting, never greets a later visit.
    func dropClipboardQuestion() {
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
            store(change)
            return nil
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
        case .change(let picked, _, _): store(picked)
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
            // The file reads again: follow it.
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
