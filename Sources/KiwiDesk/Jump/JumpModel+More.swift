import KiwiDeskCore

/// Opening and closing More windows (#4539): ↩ or a click on its
/// line, or letting go of the opener there.
extension JumpModel {
    func toggleMore() {
        stayOpen()
        // Both name a row by its place.
        refusedRow = nil
        revealedRow = nil
        let gone = goneRows
        moveStrip(slides: true) {
            $0.drop(gone)
            $0.toggleMore()
        }
        // A closed window can have been the section's last.
        guard list.moreIndex != nil else { return onAnnounce(selectionSpoken) }
        onAnnounce(
            JumpMoreText.toggled(
                list.moreCount,
                open: list.isMoreOpen,
                selection: list.isOnMore ? nil : selectionSpoken
            )
        )
    }
}
