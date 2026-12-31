import CoreGraphics

/// Whether macOS lets KiwiDesk read other apps' windows as pictures
/// (Screen Recording, #4528): the one home of both calls. Only the
/// Space overview asks, and only on the user's own press.
public struct ScreenCaptureAccess: Sendable {
    /// Shows nothing and asks nobody.
    public var isGranted: @MainActor @Sendable () -> Bool
    /// Asks macOS, which shows its request once per app; after a
    /// refusal this does nothing and answers false.
    public var request: @MainActor @Sendable () -> Bool

    public init(
        isGranted: @escaping @MainActor @Sendable () -> Bool,
        request: @escaping @MainActor @Sendable () -> Bool
    ) {
        self.isGranted = isGranted
        self.request = request
    }

    public static let live = ScreenCaptureAccess(
        isGranted: { CGPreflightScreenCaptureAccess() },
        request: { CGRequestScreenCaptureAccess() }
    )
}
