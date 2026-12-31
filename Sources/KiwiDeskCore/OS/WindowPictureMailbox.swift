import os

/// Holds one stream's newest picture until the main actor takes it:
/// a stalled main actor owes one hand-over, never one per picture.
final class WindowPictureMailbox: Sendable {
    private let newest = OSAllocatedUnfairLock<WindowPicture?>(
        initialState: nil
    )

    /// Whether the caller schedules the hand-over.
    func put(_ picture: WindowPicture) -> Bool {
        newest.withLock {
            defer { $0 = picture }
            return $0 == nil
        }
    }

    func take() -> WindowPicture? {
        newest.withLock {
            defer { $0 = nil }
            return $0
        }
    }
}
