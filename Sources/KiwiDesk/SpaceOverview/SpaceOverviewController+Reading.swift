import AppKit
import KiwiDeskCore

/// The desk moves on under the open overview: a turn's events owe one
/// read together, after the last of them (#4347).
extension SpaceOverviewController {
    func watch() {
        opening?.sink = core.bus.addSink { [weak self] event, _ in
            self?.heard(event)
        }
        // No event: Core draws its own bars again, and these are pictures.
        opening?.fontSet = NotificationCenter.default.addObserver(
            forName: NSFont.fontSetChangedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.oweRead() }
        }
    }

    /// Exhaustive, so a new event is sorted by hand.
    enum Hearing: Equatable { case read, close }

    static func hearing(_ event: KiwiNotification) -> Hearing {
        switch event {
        case .monitorChange: .close
        // A layer has its own item on the Space Bar.
        case .layerChange, .spaceChange, .layoutChange, .focusChange,
            .desktopChange, .lineupChange, .lookChange, .windowCreated,
            .windowDestroyed, .windowMovedToSpace:
            .read
        }
    }

    private func heard(_ event: KiwiNotification) {
        // Sent ahead of the focus the move brings, whatever asked for
        // it. One that follows changes the Space next, and closes.
        if event == .windowMovedToSpace { keepKeys() }
        if event == .spaceChange { keepsKeysFrom = nil }
        switch Self.hearing(event) {
        case .read: oweRead()
        // The screens are not where the panels are.
        case .close: closeAtOnce()
        }
    }

    /// A Desktop switch's windows are read (`wireDesktopReaders`).
    func desktopsRead() {
        guard isOpen else { return }
        findWallpapers()
        oweRead()
    }

    /// The looks draw at once; the frames may have changed with them.
    func settingsChanged() {
        guard let opening else { return }
        for view in opening.views {
            view.look = core.spaceBarLook(on: view.column.display)
            view.ringHex = core.tiler.settings.borderStyle.focusedColor
        }
        oweRead()
    }

    /// A layout pass ended, or an event came. A title alone changes
    /// neither (`titleChanged`).
    func oweRead() {
        guard isOpen, !owesRead else { return }
        owesRead = true
        after(0) { [weak self] in
            guard let self, owesRead else { return }
            // Ahead of the read, which can settle the lineup and raise
            // its own event.
            owesRead = false
            opening?.model.reload()
        }
    }
}
