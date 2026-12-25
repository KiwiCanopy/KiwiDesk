import Foundation

/// The history turned on, off, stopped and tried again (#4167).
extension ClipboardRecorder {
    /// Follows the stored settings, once per launch, after `init.lua`
    /// has run; a config reload calls `apply`, or this would start
    /// over. Only a file that reads as off finishes a delete cut short.
    func resume() async {
        switch file.read() {
        case .absent:
            stop()
            isOn = false
        case .corrupt, .newer:
            // An open side stays, to try again from.
            halt()
            // Turned off, the file stays and the history does not.
            isOn = file.vault.hasHistory
            status = .unavailable(.settings)
        case .loaded(let settings) where settings.isEnabled:
            await start(settings)
        case .loaded:
            stop()
            isOn = false
            if file.vault.hasHistory { _ = await deleteHistory() }
        }
    }

    /// Opens the history and records from the next copy on. A repeat
    /// starts over, which is also the way back from unavailable: no
    /// timer asks a history that did not open again, since a locked
    /// keychain may put up a prompt each time. So a caller is a
    /// launch or an act of the user.
    func start(_ settings: ClipboardSettings) async {
        halt()
        self.settings = settings
        isOn = true
        status = .opening
        let run = run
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
    func retry() async {
        switch status {
        case .unavailable(.store): await start(settings)
        case .unavailable(.settings): await resume()
        case .off, .opening, .recording, .unavailable(.readsDenied): break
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
    /// where something is still left to delete.
    func turnOff() async throws -> Bool {
        // Never the live settings: they may hold a session's values.
        var off = ClipboardSettings()
        if case .loaded(let stored) = file.read() { off = stored }
        off.isEnabled = false
        try file.write(off)
        stop()
        isOn = false
        return await deleteHistory()
    }

    private func deleteHistory() async -> Bool {
        // Asked first, so a `start` meanwhile opens after it.
        let gone = await store.deleteEverything()
        await closing?.value
        onChange()
        if !gone { onLog("clipboard: history not fully deleted") }
        return gone
    }

    /// Settings changed while recording; the next copy follows them.
    func apply(_ settings: ClipboardSettings) {
        self.settings = settings
        ticksToSweep = 0
        // The next copy is judged by the new limits.
        refusal = nil
    }
}
