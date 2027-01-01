import Foundation

/// The history turned on, off, stopped and tried again (#4167).
extension ClipboardRecorder {
    /// KiwiDesk begins to manage windows, `init.lua` run. A config
    /// reload never comes here, or each would ask the keychain.
    func launch() {
        isLive = true
        // Whether it is on is known since `adoptStored`, before
        // anything listened.
        onSwitch()
        follow()
    }

    /// KiwiDesk's window management ends.
    func shutDown() {
        isLive = false
        stop()
    }

    func resume() async { await follow().value }

    /// Follows the stored settings. Only a file that reads as off
    /// finishes a delete cut short. All but the opening and the delete
    /// is done as it returns, so a `stop` right after it holds.
    @discardableResult
    func follow() -> Task<Void, Never> {
        let found = readStored()
        switch found {
        case .absent:
            stop()
            adopt(found)
        case .corrupt, .newer:
            // An open side stays, to try again from.
            halt()
            adopt(found)
            status = .unavailable(.settings)
        case .loaded(let settings) where settings.isEnabled:
            return open(settings)
        case .loaded:
            stop()
            adopt(found)
            if owesDelete {
                let deleting = deleteHistory()
                return Task { _ = await deleting.value }
            }
        }
        return Task {}
    }

    /// What the file says, save an "off" this run could not store: a
    /// missing file beside a history otherwise reads as damage.
    func readStored() -> ClipboardSettingsFile.Stored {
        isOffOwed ? .loaded(stored) : file.readBesideHistory()
    }

    /// Any file there by now speaks for itself.
    private var isOffOwed: Bool {
        owesOff && !isOn && file.read() == .absent
    }

    /// Takes up what the file says and opens nothing: Settings may
    /// show it before KiwiDesk manages any window (`launch`).
    func adoptStored() { adopt(file.readBesideHistory()) }

    private func adopt(_ found: ClipboardSettingsFile.Stored) {
        switch found {
        case .absent:
            stored = ClipboardSettings()
            knowsStored = true
            isOn = false
        case .loaded(let settings):
            stored = settings
            knowsStored = true
            isOn = settings.isEnabled
        // Turned off, no history is there.
        case .corrupt, .newer: isOn = file.vault.hasHistory
        }
    }

    /// Whether the user turned the history off and some of it is
    /// still there. The file has to say so: `isOn` false alone does
    /// not tell a delete that is owed.
    var owesDelete: Bool {
        guard !isOn, !isDeleting, file.vault.hasHistory,
            case .loaded(let settings) = readStored()
        else { return false }
        return !settings.isEnabled
    }

    /// Opens the history and records from the next copy on. A repeat
    /// starts over, which is also the way back from unavailable: no
    /// timer asks a history that did not open again, since a locked
    /// keychain may put up a prompt each time. So a caller is a
    /// launch or an act of the user.
    func start(_ settings: ClipboardSettings) async {
        await open(settings).value
    }

    /// `start`, its opening left to the task.
    @discardableResult
    func open(_ settings: ClipboardSettings) -> Task<Void, Never> {
        halt()
        stored = settings
        knowsStored = true
        isOn = true
        guard !loads.isUnknown else {
            status = .unavailable(.config)
            return Task {}
        }
        status = .opening
        let run = run
        return Task { await openStore(run) }
    }

    private func openStore(_ run: Int) async {
        // Stopped before this ran: the keychain is not asked.
        guard run == self.run else { return }
        do {
            let fresh = try await store.open()
            guard run == self.run else { return }
            if let fresh {
                onLog("clipboard: history started fresh, \(fresh)")
            }
            status = .recording
            watch = ClipboardWatch()
            ticksToSweep = 0
            timer = machine.every(Self.interval) { [weak self] in
                self?.tick()
            }
            tick()
        } catch {
            guard run == self.run else { return }
            status = .unavailable(.store(error))
        }
    }

    /// "Try Again" in KiwiHub's side: an act of the user, so the
    /// keychain may ask once more. A history that is open, or off,
    /// stays as it is.
    @discardableResult
    func retry() -> Task<Void, Never> {
        switch status {
        case .unavailable(.store): open(stored)
        case .unavailable(.settings): follow()
        case .off, .opening, .recording, .unavailable(.readsDenied),
            .unavailable(.config):
            Task {}
        }
    }

    /// Stops recording and keeps the history. KiwiHub's side, if
    /// open, is over: nothing else might say so.
    func stop() {
        leave()
        halt()
    }

    func halt() {
        run += 1
        timer?.cancel()
        timer = nil
        capture = nil
        turn.cancel()
        hasFailed = false
        refusal = nil
        status = .off
    }

    /// Turns the feature off for good: the settings say so first, so
    /// a delete cut short is finished at the next `resume`. False
    /// where something is still left to delete; what cannot be stored
    /// is thrown before anything stops. On a full disk the file goes
    /// instead, since the history may be what fills it, and "off" is
    /// stored as soon as it fits (#4355).
    func turnOff() throws(ClipboardSettingsFailure) -> Task<Bool, Never> {
        let found = readStored()
        // Never turned on: off leaves no file behind.
        if found == .absent, !isOn, !file.vault.hasHistory {
            return Task { true }
        }
        // Never the live settings: they may hold a session's values.
        var off = ClipboardSettings()
        if case .loaded(let stored) = found { off = stored }
        off.isEnabled = false
        // An "off" from an earlier try stays; an "on" left there would
        // record again after a crash.
        if try !writeIfRoom(off), file.read() != .loaded(off) {
            do { try file.remove() } catch { throw .notWritten }
            // Its own room may be enough. With the file gone, no
            // failure may stop the delete.
            if (try? writeIfRoom(off)) != true { owesOff = true }
        }
        stop()
        stored = off
        isOn = false
        return deleteHistory()
    }

    private func deleteHistory() -> Task<Bool, Never> {
        deletes += 1
        lastClear = nil
        clears += 1
        onChange()
        return Task {
            // Asked first, so a `start` meanwhile opens after it.
            let gone = await store.deleteEverything()
            await closing?.value
            if isOffOwed { _ = try? writeIfRoom(stored) }
            deletes -= 1
            onChange()
            if !gone { onLog("clipboard: history not fully deleted") }
            return gone
        }
    }
}
