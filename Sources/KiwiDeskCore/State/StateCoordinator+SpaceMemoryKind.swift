import Foundation

/// What a Space remembers of a window that is not up, split from
/// `StateCoordinator+SpaceMemory.swift` for size (§2).
extension StateCoordinator {
    /// Tracks origin and provenance of remembered window space associations
    /// (`StateSnapshot.adopt`, #1010).
    enum SpaceMemory: Sendable, Equatable {
        /// Window departure observed by destroy fold.
        case departed(SpaceID)
        /// Filed from session snapshot before window discovery.
        case restored(SpaceID)
        /// Put in the Dock from this row (#4236): a place, no
        /// promise to come back to the Space.
        case minimized(SpaceID)

        /// The row the window holds a place in.
        var space: SpaceID {
            switch self {
            case .departed(let space), .restored(let space),
                .minimized(let space):
                return space
            }
        }

        /// The Space the window will come back to.
        var returnsTo: SpaceID? {
            switch self {
            case .departed(let space), .restored(let space): space
            case .minimized: nil
            }
        }

        /// The same kind of memory, naming another Space.
        func moved(to space: SpaceID) -> Self {
            switch self {
            case .departed: .departed(space)
            case .restored: .restored(space)
            case .minimized: .minimized(space)
            }
        }
    }
}
