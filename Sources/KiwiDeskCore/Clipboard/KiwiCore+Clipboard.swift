import Foundation

/// The history as KiwiHub may show it. One that cannot be read is
/// told from an empty one: its files are all still there.
public enum ClipboardReading: Equatable, Sendable {
    /// Newest copy first.
    case items([ClipboardItem])
    case unavailable(Reason)

    public enum Reason: Equatable, Sendable {
        /// Off, or not open yet.
        case notOpen
        /// The keychain refused its key; it may be locked.
        case key
        case newerFormat
        /// A file or this Mac's hardware id did not read.
        case files
        case settings
        /// `init.lua` failed at the launch; a load that runs clean
        /// opens the history.
        case config
    }
}

/// Whether new copies are kept, apart from whether the history can
/// be read.
public enum ClipboardRecordingState: Equatable, Sendable {
    /// The user has the feature off.
    case off
    /// On, and stopped with KiwiDesk's window management.
    case stopped
    case opening
    /// `clipboardReading` says why.
    case unavailable
    case recording
    /// macOS refuses KiwiDesk every read of the pasteboard.
    case readsDenied
    /// The favorites leave no room, and they are never dropped.
    case favoritesFillLimit
}

/// The clipboard history's door for the GUI (#4167). It hands over
/// structure, and logs neither content nor a use of it.
extension KiwiCore {
    public var isClipboardOn: Bool { clipboard.isOn }

    /// The history, its recording or why a copy was not kept
    /// changed. It carries nothing: ask again. One slot.
    public var onClipboardChange: @MainActor () -> Void {
        get { clipboard.onChange }
        set { clipboard.onChange = newValue }
    }

    public func clipboardReading() async -> ClipboardReading {
        if let items = try? await clipboard.store.items {
            return .items(items)
        }
        return .unavailable(clipboard.unavailableReason)
    }

    public var clipboardRecording: ClipboardRecordingState {
        switch clipboard.status {
        case .off: return clipboard.isOn ? .stopped : .off
        case .opening: return .opening
        case .unavailable(.store), .unavailable(.settings),
            .unavailable(.config):
            return .unavailable
        case .unavailable(.readsDenied): return .readsDenied
        case .recording:
            return clipboard.refusal == .favoritesFillLimit
                ? .favoritesFillLimit : .recording
        }
    }

    /// Why nothing is recorded where `clipboardRecording` is
    /// `.unavailable`, else nil. The items may read all the same: a
    /// history that was open stays open over settings that do not.
    public var clipboardUnavailableReason: ClipboardReading.Reason? {
        clipboardRecording == .unavailable
            ? clipboard.unavailableReason : nil
    }

    /// The small PNG of an image, nil where it has none.
    public func clipboardThumbnail(of id: UUID) async -> Data? {
        try? await clipboard.store.data(of: id, .preview)
    }

    /// Asks a history that did not open again. Only for an act of
    /// the user: macOS may put up a keychain prompt.
    public func retryClipboard() async { await clipboard.retry().value }

    /// The same for a command, which answers before it is open.
    func tryClipboardAgain() { clipboard.retry() }

    // MARK: The side

    /// KiwiHub's side opened. Answers the app a paste would go to:
    /// the one in front, which KiwiHub never becomes. A side whose
    /// recording reads `.stopped` is over and enters again.
    public func enterClipboard() -> ClipboardPasteTarget? {
        clipboard.enter()
        return clipboard.machine.frontPID().map(ClipboardPasteTarget.init)
    }

    /// The side closed: deleted items are erased and every text read
    /// for a search is let go.
    public func leaveClipboard() { clipboard.leave() }

    /// The items `query` finds, none for a blank one; nil where the
    /// search was cancelled, the side is not open or the history is
    /// not. `appNames` are by bundle ID. A long search hands over the
    /// start of its answer through `onPart`.
    public func searchClipboard(
        _ query: String,
        appNames: [String: String],
        onPart: @Sendable ([ClipboardMatch]) async -> Void = { _ in }
    ) async -> [ClipboardMatch]? {
        await clipboard.find(query, appNames: appNames, onPart: onPart)
    }

    // MARK: Acts

    /// Puts an item on the pasteboard, as text alone where `plain`.
    public func pickClipboardItem(
        _ id: UUID,
        plain: Bool
    ) async -> ClipboardPickOutcome {
        await clipboard.pick(id, plain: plain)
    }

    /// Whether KiwiDesk may press ⌘V: without the Accessibility grant
    /// a pick only copies.
    public var canPasteClipboard: Bool { clipboard.machine.canPressKeys() }

    /// Presses ⌘V for a pick, once KiwiHub is off the screen.
    public func pasteClipboardPick(
        _ written: ClipboardWrite,
        into target: ClipboardPasteTarget?
    ) async -> ClipboardPasteOutcome {
        await clipboard.paste(written, into: target)
    }

    /// False where nothing changed.
    public func setClipboardFavorite(
        _ id: UUID,
        _ isFavorite: Bool
    ) async -> Bool {
        await clipboard.setFavorite(id, isFavorite)
    }

    /// Deletes an item; `undoClipboardDelete` has it back until
    /// `leaveClipboard`, and never with no side open. False where
    /// nothing was deleted.
    public func deleteClipboardItem(_ id: UUID) async -> Bool {
        await clipboard.delete(id)
    }

    public func undoClipboardDelete() async -> ClipboardUndoOutcome {
        await clipboard.undoDelete()
    }

    /// Whether `item` is older than the user keeps items: only being
    /// a favorite still holds it.
    public func isPastClipboardLimit(_ item: ClipboardItem) -> Bool {
        clipboard.isPastLimit(item)
    }
}

extension ClipboardRecorder {
    var unavailableReason: ClipboardReading.Reason {
        switch status {
        case .unavailable(.store(.key)): return .key
        case .unavailable(.store(.newerFormat)): return .newerFormat
        case .unavailable(.store(.device)), .unavailable(.store(.files)):
            return .files
        case .unavailable(.settings): return .settings
        case .unavailable(.config): return .config
        case .off, .opening, .recording, .unavailable(.readsDenied):
            return .notOpen
        }
    }
}
