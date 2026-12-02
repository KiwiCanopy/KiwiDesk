import AppKit

extension SpaceBarOverlay {
    /// This section as a shelf places it, nil while hidden: what
    /// the live shelf and a look card's alike place (#3777).
    var section: ShelfOverlay.Section? {
        guard isVisible, let slot = shownStrip else { return nil }
        return .init(
            view: root,
            slot: slot,
            plate: plateFrame,
            content: contentFrame
        )
    }
}

extension AppBarOverlay {
    /// This section as a shelf places it, nil while hidden.
    var section: ShelfOverlay.Section? {
        guard isVisible, let slot = shownStrip else { return nil }
        return .init(
            view: root,
            slot: slot,
            plate: plateFrame,
            content: contentFrame
        )
    }
}
