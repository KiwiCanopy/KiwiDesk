import os

/// Z-order raise generation (#418/#425) in a lock, not on the
/// main actor: the drain reads it between raises to abandon a
/// superseded sequence (#684). Only the main actor mints one, by
/// `stampZOrderRaise`: a stray `bump()` would invalidate every
/// in-flight sequence's identity.
final class ZOrderGeneration: Sendable {
    private let current = OSAllocatedUnfairLock(initialState: 0)

    var value: Int { current.withLock { $0 } }

    /// Starts a new sequence, returning its generation.
    @MainActor
    func bump() -> Int {
        current.withLock {
            $0 += 1
            return $0
        }
    }
}
