import Foundation

/// Why the clipboard settings could not be changed.
public enum ClipboardSettingsFailure: Error, Equatable, Sendable {
    /// A newer KiwiDesk wrote the file.
    case newerFormat
    /// The file does not read, and a history is still there.
    case unreadable
    /// Nothing was stored; the disk may be full.
    case notWritten
    /// The history is off, and off stores no setting.
    case off
    /// The history is being deleted.
    case deleting
    /// An earlier history is still to be deleted, and turning on
    /// would open it again.
    case deleteOwed
}

/// One setting the user changes.
public enum ClipboardSettingChange: Equatable, Sendable {
    case removeAfter(ClipboardSettings.RemoveAfter)
    /// Megabytes, 0 for no limit.
    case historyLimit(Int)
    /// Megabytes, 0 for no limit.
    case skipLargerThan(Int)
    /// Seconds, 0 for no merging.
    case mergeWithin(TimeInterval)
    /// By `AppRef.listKey`; the built-in apps stay skipped.
    case skipApps([String])
    case recordsRemoteCopies(Bool)
}

extension ClipboardSettings {
    mutating func apply(_ change: ClipboardSettingChange) {
        switch change {
        case .removeAfter(let value): removeAfter = value
        case .historyLimit(let value): historyLimit = max(value, 0)
        case .skipLargerThan(let value): skipLargerThan = max(value, 0)
        case .mergeWithin(let value): mergeWithin = max(value, 0)
        case .skipApps(let value): skipApps = value
        case .recordsRemoteCopies(let value): recordsRemoteCopies = value
        }
    }
}

/// The settings (#4167): `stored` alone is ever written, and
/// `settings` is what holds, with this session's values over it.
extension ClipboardRecorder {
    var settings: ClipboardSettings { loads.inForce.over(stored) }

    // MARK: The user's acts

    /// Stores "on" first, then opens: `start` alone would leave a
    /// history no launch knows of. A history that does not open is a
    /// state (`status`), never a failure of this. One that is open, or
    /// opens, is left alone: each opening may be a keychain prompt.
    func turnOn() throws(ClipboardSettingsFailure) {
        guard !isDeleting else { throw .deleting }
        switch status {
        case .opening, .recording, .unavailable(.readsDenied): return
        case .off, .unavailable: break
        }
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
        guard isOn else { throw .off }
        var next = stored
        switch file.read() {
        case .newer: throw .newerFormat
        case .corrupt: throw .unreadable
        case .absent: break
        case .loaded(let found): next = found
        }
        next.isEnabled = true
        next.apply(change)
        try write(next)
        changeInForce {
            stored = next
            loads.drop(change)
        }
    }

    /// What storing `change` would delete that the settings in force
    /// keep. nil where the history cannot be read, which is not zero:
    /// the items would go once it opens.
    func preview(_ change: ClipboardSettingChange) async -> ClipboardTally? {
        var (next, session) = (stored, loads.inForce)
        next.apply(change)
        session.drop(change)
        return try? await store.tally(
            from: settings,
            to: session.over(next),
            now: machine.now()
        )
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
