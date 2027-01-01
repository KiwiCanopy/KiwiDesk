import Foundation

/// Why the clipboard settings could not be changed.
public enum ClipboardSettingsFailure: Error, Equatable, Sendable {
    /// A newer KiwiDesk wrote the file.
    case newerFormat
    /// The file does not read, or has not in this run, and a history
    /// is still there.
    case unreadable
    /// Nothing was stored; the disk may be full.
    case notWritten
    /// The settings read, or no history is there to keep: turning it
    /// on is all there is to do.
    case notNeeded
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

extension ClipboardSettingChange {
    /// Whether it may delete what `settings` keep.
    public func isStricter(than settings: ClipboardSettings) -> Bool {
        switch clamped {
        case .removeAfter(let value):
            return value.interval < settings.removeAfter.interval
        case .historyLimit(let limit):
            guard limit > 0 else { return false }
            return settings.historyLimit == 0
                || limit < settings.historyLimit
        case .skipLargerThan, .mergeWithin, .skipApps,
            .recordsRemoteCopies:
            return false
        }
    }

    /// Whether some value of it deletes items.
    public var mayDelete: Bool {
        switch self {
        case .removeAfter, .historyLimit: true
        case .skipLargerThan, .mergeWithin, .skipApps,
            .recordsRemoteCopies:
            false
        }
    }

    /// No number below 0, whichever door it comes through.
    var clamped: Self {
        switch self {
        case .historyLimit(let value): .historyLimit(max(value, 0))
        case .skipLargerThan(let value): .skipLargerThan(max(value, 0))
        case .mergeWithin(let value): .mergeWithin(max(value, 0))
        case .removeAfter, .skipApps, .recordsRemoteCopies: self
        }
    }
}

extension ClipboardSettings {
    mutating func apply(_ change: ClipboardSettingChange) {
        switch change.clamped {
        case .removeAfter(let value): removeAfter = value
        case .historyLimit(let value): historyLimit = value
        case .skipLargerThan(let value): skipLargerThan = value
        case .mergeWithin(let value): mergeWithin = value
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
        guard !owesDelete else { throw .deleteOwed }
        var next = isOn ? stored : ClipboardSettings()
        switch readStored() {
        case .newer: throw .newerFormat
        case .corrupt: throw .unreadable
        case .absent: break
        case .loaded(let found): next = found
        }
        next.isEnabled = true
        try switchOn(next)
    }

    /// The way out where the settings do not read and the history is
    /// still there: it stays, under the last settings that did read
    /// in this run, else the defaults, so a question asked first
    /// names the defaults. One that is open is not opened again: the
    /// keychain may ask.
    func turnOnWithDefaults() throws(ClipboardSettingsFailure) {
        guard !isDeleting else { throw .deleting }
        switch readStored() {
        case .newer: throw .newerFormat
        case .absent, .loaded: throw .notNeeded
        case .corrupt: break
        }
        var next = stored
        next.isEnabled = true
        switch status {
        case .opening, .recording, .unavailable(.readsDenied):
            try write(next)
            return onChange()
        case .off, .unavailable: break
        }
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
    /// choice holds. A value set for this session is never in what is
    /// written.
    func change(
        _ change: ClipboardSettingChange
    ) throws(ClipboardSettingsFailure) {
        // Off creates nothing.
        guard isOn else { throw .off }
        let next = try applying(change)
        try write(next)
        changeInForce {
            stored = next
            loads.drop(change)
        }
    }

    /// The settings this run knows with `change` made in them. Never
    /// what the file says by now: edited by hand, it could bring a
    /// shorter time along unasked. The count and the change both start
    /// from here, so they never part.
    private func applying(
        _ change: ClipboardSettingChange
    ) throws(ClipboardSettingsFailure) -> ClipboardSettings {
        switch readStored() {
        case .newer: throw .newerFormat
        case .corrupt: throw .unreadable
        case .absent, .loaded: break
        }
        guard knowsStored else { throw .unreadable }
        var next = stored
        next.isEnabled = true
        next.apply(change)
        return next
    }

    /// What storing `change` would delete that the settings in force
    /// keep. nil where the history cannot be read, which is not zero:
    /// the items would go once it opens. nil too where `change` would
    /// refuse the file.
    func preview(_ change: ClipboardSettingChange) async -> ClipboardTally? {
        guard let next = try? applying(change) else { return nil }
        var session = loads.inForce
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
        guard try writeIfRoom(settings) else { throw .notWritten }
    }

    /// `write`, answering false where the disk is full.
    func writeIfRoom(
        _ settings: ClipboardSettings
    ) throws(ClipboardSettingsFailure) -> Bool {
        do {
            try file.write(settings)
            knowsStored = true
            owesOff = false
            return true
        } catch is NewerFormatOnDisk {
            throw .newerFormat
        } catch let error where OutOfSpace.caused(error) {
            return false
        } catch {
            throw .notWritten
        }
    }

    // MARK: This session's values

    /// Sets a value for this session, for a line of `init.lua` while
    /// it runs. While the feature is off it is kept in memory alone,
    /// for when it is turned on.
    func override(_ change: ClipboardSettingChange) {
        changeInForce { loads.set(change) }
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
    /// up by it and the next copy is judged by it. Where it only moves
    /// a value between the file and the session, that is said too.
    func changeInForce(_ edit: () -> Void) {
        let before = (settings, stored, loads.inForce, loads.declared)
        edit()
        if settings != before.0 {
            ticksToSweep = 0
            refusal = nil
        }
        guard
            (settings, stored, loads.inForce, loads.declared) != before
        else { return }
        onChange()
    }
}
