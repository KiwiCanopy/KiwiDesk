import AppKit
import KiwiDeskCore

/// The Clipboard side's doors into Core (#4167), and the paste, which
/// waits for the panel to be off the screen.
extension JumpPanelController {
    func wireClipboard(_ model: JumpModel) {
        var doors = ClipboardDoors()
        doors.enter = { [core] in core.enterClipboard() }
        doors.leave = { [core] in core.leaveClipboard() }
        doors.read = { [core] in await core.clipboardReading() }
        doors.recording = { [core] in core.clipboardRecording }
        doors.pastes = { [core] in core.canPasteClipboard }
        doors.search = { [core] query, names, onPart in
            await core.searchClipboard(query, appNames: names) {
                await onPart($0)
            }
        }
        doors.thumbnail = { [core] in
            await core.clipboardThumbnail(of: $0).flatMap { NSImage(data: $0) }
        }
        doors.appName = Self.installedName
        doors.clickHold = { [weak self] in
            PanelPresence.clickHoldNow(on: self?.panel)
        }
        doors.pick = { [weak self, weak model] id, press, hold in
            await self?.pickClipboard(id, press, hold, model)
        }
        doors.setFavorite = { [core] in
            await core.setClipboardFavorite($0, $1)
        }
        doors.isPastLimit = { [core] in core.isPastClipboardLimit($0) }
        doors.delete = { [core] in await core.deleteClipboardItem($0) }
        doors.undo = { [core] in await core.undoClipboardDelete() }
        doors.retry = { [core] in await core.retryClipboard().value }
        model.clipboardDoors = doors
        presence.onOrderOut = { [weak model] in model?.dropClipboard() }
    }

    /// The history changed, or whether it records.
    func clipboardChanged() {
        guard isUp else { return }
        currentModel?.clipboardChanged()
    }

    /// Writes the item while KiwiHub is up, so a failure is told
    /// there, then closes it. A paste presses ⌘V once the panel is
    /// ordered out, and Core asks every condition again.
    private func pickClipboard(
        _ id: UUID,
        _ press: ClipboardPress,
        _ hold: TimeInterval,
        _ model: JumpModel?
    ) async -> ClipboardSide.Notice? {
        let opening = model?.clipboard?.opening
        let outcome = await core.pickClipboardItem(id, plain: press.plain)
        let write: ClipboardWrite
        switch outcome {
        case .gone: return .gone
        case .notOpen, .failed: return .pickFailed
        case .written(let written): write = written
        }
        // Closed, or another opening, while the item was read: it
        // stays on the pasteboard.
        guard let model, currentModel === model, !presence.leaving,
            let side = model.clipboard, side.opening == opening
        else { return nil }
        let after = presence.onOrderOut
        presence.onOrderOut = { [core] in
            after()
            guard !press.copies else { return Self.announceCopied() }
            Task {
                let end = await core.pasteClipboardPick(
                    write,
                    into: side.target
                )
                // After another copy, ⌘V would paste that one.
                if case .copied(let why) = end, why != .clipboardChanged {
                    Self.announceCopied()
                }
            }
        }
        if !dismiss(distrusting: false, hold: hold) {
            presence.onOrderOut = after
        }
        return nil
    }

    /// The panel is gone, so the app says it.
    private static func announceCopied() {
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [
                .announcement: ClipboardText.copied,
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ]
        )
    }

    /// An app's name, nil where it is not installed; it never starts
    /// the scan of the installed apps (#3276).
    private static func installedName(_ id: String) -> String? {
        if let name = KeybindingCatalog.snapshotName(forBundleID: id) {
            return name
        }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            .map { InstalledApps.localizedName(url: $0, path: $0.path) }
    }
}
