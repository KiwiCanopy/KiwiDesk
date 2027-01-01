import KiwiDeskCore

/// One Space's bars in the overview and their pictures (#4528). The
/// old set stands until the last picture of the next one is there, so
/// no Space shows half its bars.
@MainActor
struct SpaceOverviewBars {
    private struct Set {
        let shelf: SpaceShelf?
        var pictures: [SpaceShelfPicture] = []
        var next = 0
        /// What it may take over instead of drawing.
        let known: [SpaceShelfPicture]
    }

    /// Nil for none, or while they are not drawn yet.
    private(set) var shelf: SpaceShelf?
    private(set) var pictures: [SpaceShelfPicture] = []
    /// Whether a whole set was there once, an empty one too.
    private(set) var isDrawn = false
    private var isStale = true
    private var making: Set?

    var isOwed: Bool { isStale || making != nil }

    /// Whether one of them, or of those being drawn, may write a
    /// window's title.
    var namesWindow: Bool {
        [shelf, making?.shelf].contains { $0?.namesWindow == true }
    }

    /// Something they are drawn from may have changed.
    mutating func owe() { isStale = true }

    /// Goes on until one bar was really drawn; those that are the same
    /// cost next to nothing.
    mutating func drawOne(
        of read: () -> SpaceShelf?,
        with draw: (SpaceShelf, Int, [SpaceShelfPicture])
            -> SpaceShelfPicture?
    ) {
        if isStale {
            isStale = false
            // Reads can come faster than a set gets done.
            let known = pictures + (making?.pictures ?? [])
            making = Set(shelf: read(), known: known)
        }
        guard var set = making else { return }
        let count = set.shelf?.count ?? 0
        var isNew = false
        while !isNew, set.next < count, let shelf = set.shelf {
            let picture = draw(shelf, set.next, set.known)
            set.next += 1
            guard let picture else { continue }
            isNew = !set.known.contains(picture)
            set.pictures.append(picture)
        }
        guard set.next >= count else {
            making = set
            return
        }
        making = nil
        shelf = set.shelf
        pictures = set.pictures
        isDrawn = true
    }
}
