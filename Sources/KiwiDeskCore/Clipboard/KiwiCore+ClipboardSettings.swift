import Foundation

/// The clipboard history's settings for the GUI (#4167): what the
/// Clipboard row and the Clipboard history card read and do. A
/// failure to open is `clipboardRecording`'s to say, never a door's.
extension KiwiCore {
    /// What holds now, this session's values included.
    public var clipboardSettings: ClipboardSettings { clipboard.settings }

    /// Whether `init.lua` sets what `change` changes, so that a choice
    /// made in Settings holds only until it loads again.
    public func luaSetsClipboard(_ change: ClipboardSettingChange) -> Bool {
        clipboard.loads.declares(change)
    }

    /// Why the settings file cannot be changed, nil where it can.
    public var clipboardSettingsProblem: ClipboardSettingsFailure? {
        switch clipboard.readStored() {
        case .absent, .loaded: nil
        case .corrupt: .unreadable
        case .newer: .newerFormat
        }
    }

    /// False where `clipboardSettings` are only the defaults, because
    /// the file has not read in this run.
    public var knowsClipboardSettings: Bool { clipboard.knowsStored }

    public var isDeletingClipboard: Bool { clipboard.isDeleting }

    /// Off, with something of the history a delete left behind:
    /// `turnOffClipboard` tries again.
    public var owesClipboardDelete: Bool { clipboard.owesDelete }

    /// Turns the history on, from the next copy on.
    public func turnOnClipboard() throws(ClipboardSettingsFailure) {
        try clipboard.turnOn()
    }

    /// Turns it on and keeps the history where the settings do not
    /// read. Items past the default limits may go, so ask first.
    public func turnOnClipboardWithDefaults()
        throws(ClipboardSettingsFailure)
    {
        try clipboard.turnOnWithDefaults()
    }

    /// Turns it off, then deletes the history and its key; the task
    /// answers false where something is still left to delete.
    @discardableResult
    public func turnOffClipboard() throws(ClipboardSettingsFailure)
        -> Task<Bool, Never>
    {
        try clipboard.turnOff()
    }

    /// What a change would delete: ask the user first where it is not
    /// zero. nil where the history cannot be read; a stricter value
    /// then deletes once it can.
    public func previewClipboard(
        _ change: ClipboardSettingChange
    ) async -> ClipboardTally? {
        await clipboard.preview(change)
    }

    /// Whether the favorites alone would fill a history limit of
    /// `megabytes`, so that no new copy is kept. False where the
    /// history cannot be read.
    public func clipboardFavoritesFill(megabytes: Int) async -> Bool {
        await clipboard.favoritesFill(
            ClipboardSettings.bytes(megabytes: megabytes)
        )
    }

    public func changeClipboard(
        _ change: ClipboardSettingChange
    ) throws(ClipboardSettingsFailure) {
        try clipboard.change(change)
    }

    // MARK: Clear History…

    /// Settles a range's dates; use one scope for the count and the
    /// clear.
    public func clipboardClearScope(
        _ range: ClipboardClearRange
    ) -> ClipboardClearScope {
        ClipboardClearScope(
            dates: range.dates(
                now: clipboard.machine.now(),
                calendar: .current
            )
        )
    }

    /// nil where the history cannot be read.
    public func tallyClipboard(
        _ scope: ClipboardClearScope,
        includingFavorites: Bool
    ) async -> ClipboardTally? {
        await clipboard.tally(scope, includingFavorites: includingFavorites)
    }

    /// Deletes for good. False where the history is closed or some of
    /// it is still on the disk.
    public func clearClipboard(
        _ scope: ClipboardClearScope,
        includingFavorites: Bool
    ) async -> Bool {
        await clipboard.clear(scope, includingFavorites: includingFavorites)
    }
}
