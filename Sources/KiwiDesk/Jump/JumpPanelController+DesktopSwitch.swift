import Foundation
import KiwiDeskCore

/// KiwiHub stands on every macOS Desktop, so one can switch under
/// it: the Spaces side then reads the desk again as the arriving
/// Desktop's windows come in (#4233), and when the lineup shown or
/// the screens change (#4229). A lineup defined or deleted unshown
/// raises nothing: a press of it is refused, and reads again.
/// Windows arrive several to a turn, so a turn's events owe one read
/// together (#4347). The same sink hears a window leave, for the
/// Windows side's rows (#4539).
extension JumpPanelController {
    func watchDesktops() {
        endDesktopWatch()
        desktopSink = core.bus.addSink { [weak self] event, _ in
            guard let self else { return }
            if event == .windowDestroyed { dropGoneRows() }
            guard
                Self.changesLineups(event)
                    || desktopSwitched && Self.movesWindows(event)
            else { return }
            oweDesktopRead()
        }
    }

    /// A Desktop switch's windows are read; the app hands Core's one
    /// hook on to every reader (#4528).
    func desktopsRead() {
        guard desktopSink != nil else { return }
        desktopSwitched = true
        oweDesktopRead()
    }

    /// Next turn, once the event's own handling is over.
    private func dropGoneRows() {
        after(0) { [weak self] in
            guard let self, isUp else { return }
            currentModel?.windowGone()
        }
    }

    /// `isUp`, not `isOpen`: a switch's reads can land before the
    /// panel's turn to come up.
    private func oweDesktopRead() {
        guard isUp, !owesDesktopRead else { return }
        owesDesktopRead = true
        // The model up by then, so a read owed across a close and a
        // reopening lands once, on the new one.
        after(0) { [weak self] in
            guard let self, owesDesktopRead else { return }
            owesDesktopRead = false
            guard isUp else { return }
            currentModel?.refreshDesktops()
        }
    }

    /// The parts of a row changed while the panel is up (#4460): a
    /// row or a verb may switch them from outside.
    func spacePartsChanged() {
        guard let drawn = currentModel?.desktops?.state.overview.spaceParts,
            drawn != core.appWide.kiwiHubSpaceParts.shown
        else { return }
        oweDesktopRead()
    }

    func endDesktopWatch() {
        owesDesktopRead = false
        desktopSwitched = false
        guard let token = desktopSink else { return }
        core.bus.removeSink(token)
        desktopSink = nil
    }

    /// Whether `event` changes the lineups offered or the one shown.
    static func changesLineups(_ event: KiwiNotification) -> Bool {
        event == .lineupChange || event == .monitorChange
    }

    /// Whether `event` can move a window between lines.
    static func movesWindows(_ event: KiwiNotification) -> Bool {
        switch event {
        case .windowCreated, .windowDestroyed, .windowMovedToSpace,
            .spaceChange:
            true
        default:
            false
        }
    }
}
