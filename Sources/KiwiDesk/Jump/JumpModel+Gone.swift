import KiwiDeskCore

/// A row whose window left while the panel is up (#4539): a popup a
/// titled rule lists closes as KiwiHub takes the keyboard, just after
/// the list was read. Only an extra row leaves by itself, and only
/// while the user has not touched the list, so no key lands on a row
/// that moved up; a row already gone is never acted on.
extension JumpModel {
    /// The extra rows whose window Core no longer holds.
    var goneRows: Set<JumpEntry.Target> {
        Set(
            list.snapshot.entries.lazy
                .filter { $0.isExtra && !self.holds($0.target) }
                .map(\.target)
        )
    }

    /// A window left Core's state.
    func windowGone() {
        guard !leaving, !touched else { return }
        let gone = goneRows
        guard !gone.isEmpty else { return }
        lose(gone)
    }

    /// A pick on a row whose window is gone: the row leaves, the
    /// panel stays open and nothing else is picked in its place.
    func pickGone(_ target: JumpEntry.Target) {
        stayOpen()
        lose([target])
        onDeadKey()
    }

    private func lose(_ gone: Set<JumpEntry.Target>) {
        let before = list.selectedID
        // Both name a row by its place.
        refusedRow = nil
        revealedRow = nil
        moveStrip { $0.drop(gone) }
        guard scope == .windows, list.selectedID != before
        else { return }
        onAnnounce(selectionSpoken)
    }
}
