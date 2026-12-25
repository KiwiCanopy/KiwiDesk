import Foundation

/// Why the clipboard settings could not be changed.
public enum ClipboardSettingsFailure: Error, Equatable, Sendable {
    /// A newer KiwiDesk wrote the file.
    case newerFormat
    /// The file does not read, and a history is still there.
    case unreadable
    /// Nothing was stored; the disk may be full.
    case notWritten
    /// An earlier history is still to be deleted, and turning on
    /// would open it again.
    case deleteOwed
}

/// One row of the Clipboard history card.
public enum ClipboardSettingChange: Equatable, Sendable {
    case removeAfter(ClipboardSettings.RemoveAfter)
    /// Megabytes, 0 for no limit.
    case historyLimit(Int)
    /// Megabytes, 0 for no limit.
    case skipLargerThan(Int)
    case recordsRemoteCopies(Bool)
}

/// The settings (#4167): `stored` alone is ever written, and
/// `settings` is what holds, with this session's values over it.
extension ClipboardRecorder {
    var settings: ClipboardSettings { loads.inForce.over(stored) }

    // MARK: The user's acts

    /// Stores "on" first, then opens: `start` alone would leave a
    /// history no launch knows of. A history that does not open is a
    /// state (`status`), never a failure of this.
    func turnOn() throws(ClipboardSettingsFailure) {
        var next = ClipboardSettings()
        switch file.read() {
        case .newer: throw .newerFormat
        case .corrupt where file.vault.hasHistory: throw .unreadable
        case .absent, .corrupt: break
        case .loaded(let stored): next = stored
        }
        guard isOn || !file.vault.hasHistory else { throw .deleteOwed }
        next.isEnabled = true
        try switchOn(next)
    }

    /// The way out where the settings do not read and the history is
    /// still there: it stays, under the default settings.
    func turnOnWithDefaults() throws(ClipboardSettingsFailure) {
        guard case .corrupt = file.read() else { return try turnOn() }
        var next = ClipboardSettings()
        next.isEnabled = true
        try switchOn(next)
    }

    private func switchOn(
        _ next: ClipboardSettings
    ) throws(ClipboardSettingsFailure) {
        try write(next)
        guard isLive else {
            halt()
            stored = next
            isOn = true
            return
        }
        open(next)
    }

    /// Stores one changed value and drops the session's own, so the
    /// choice holds. The file is read again first: a value set for
    /// this session is never in what is written.
    func change(
        _ change: ClipboardSettingChange
    ) throws(ClipboardSettingsFailure) {
        // Off creates nothing.
        guard isOn else { throw .notWritten }
        var next = stored
        switch file.read() {
        case .newer: throw .newerFormat
        case .corrupt: throw .unreadable
        case .absent: break
        case .loaded(let found): next = found
        }
        next.isEnabled = true
        switch change {
        case .removeAfter(let value): next.removeAfter = value
        case .historyLimit(let value): next.historyLimit = max(value, 0)
        case .skipLargerThan(let value): next.skipLargerThan = max(value, 0)
        case .recordsRemoteCopies(let value): next.recordsRemoteCopies = value
        }
        try write(next)
        changeInForce {
            stored = next
            switch change {
            case .removeAfter: break
            case .historyLimit: loads.drop(\.historyLimit)
            case .skipLargerThan: loads.drop(\.skipLargerThan)
            case .recordsRemoteCopies: loads.drop(\.recordsRemoteCopies)
            }
        }
    }

    /// The one writer of the file. It takes a whole value, so a
    /// caller passes what was read from it and never `settings`.
    func write(
        _ settings: ClipboardSettings
    ) throws(ClipboardSettingsFailure) {
        do {
            try file.write(settings)
        } catch is NewerFormatOnDisk {
            throw .newerFormat
        } catch {
            throw .notWritten
        }
    }

    // MARK: This session's values

    /// Sets a value for this session. While the feature is off it is
    /// kept in memory alone, for when it is turned on.
    func override(_ edit: (inout ClipboardOverrides) -> Void) {
        changeInForce { loads.set(edit) }
    }

    func beginConfigLoad() { loads.begin() }

    func abandonConfigLoad() { loads.abandon() }

    /// `init.lua` has run whole: its values take over, and a history
    /// that waited for them opens.
    func finishConfigLoad() {
        let waited = loads.isUnknown
        changeInForce { loads.finish() }
        if waited, !loads.isUnknown, isLive { follow() }
    }

    /// Runs `edit`; where it changes what holds, the next tick cleans
    /// up by it and the next copy is judged by it.
    func changeInForce(_ edit: () -> Void) {
        let before = settings
        edit()
        guard settings != before else { return }
        ticksToSweep = 0
        refusal = nil
        onChange()
    }
}
