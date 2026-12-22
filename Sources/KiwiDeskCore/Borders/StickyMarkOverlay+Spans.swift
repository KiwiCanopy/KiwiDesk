import AppKit

extension StickyMarkOverlay {
    /// Joins every Desktop only while its window is carried (#1145),
    /// where a panel on one Desktop would strand on the origin; else
    /// it slides away with its window (#4233). Leaving that re-homes
    /// the panel, as `OverflowMarkOverlay.setSpans` does.
    func setSpans(_ on: Bool) {
        guard on != spans else { return }
        spans = on
        guard let panel else { return }
        if on {
            panel.collectionBehavior.insert(.canJoinAllSpaces)
        } else {
            panel.collectionBehavior.remove(.canJoinAllSpaces)
            if panel.isVisible { panel.orderOut(nil) }
            oweOrder()
        }
    }
}
