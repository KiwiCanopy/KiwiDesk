import CoreVideo
import Foundation

/// One picture of a window. Holds the pixel buffer, not its surface
/// alone, so a stream cannot reuse it while it is shown.
public struct WindowPicture: @unchecked Sendable {
    // Written before it is handed over and never after.
    private let buffer: CVPixelBuffer

    init(_ buffer: CVPixelBuffer) { self.buffer = buffer }

    /// What a `CALayer.contents` takes. Keep the picture itself as
    /// long as the layer shows it.
    public var contents: Any? {
        CVPixelBufferGetIOSurface(buffer)?.takeUnretainedValue()
    }
}

/// Why a stream stopped on its own.
enum WindowPictureStop: Sendable, Equatable {
    /// The user ended the capture from macOS, or took the
    /// permission back.
    case byUser
    case failed
}

/// What `WindowPictures` needs from macOS; the seam its suite fakes.
protocol WindowPictureBackend: Sendable {
    /// Nil where the window cannot be read.
    func still(of want: WindowPictures.Want) async -> WindowPicture?
    /// Throws where the stream does not start. `deliver` and
    /// `stopped` may be called on any thread, before this returns
    /// included.
    func start(
        _ want: WindowPictures.Want,
        deliver: @escaping @Sendable (WindowPicture) -> Void,
        stopped: @escaping @Sendable (WindowPictureStop) -> Void
    ) async throws -> any WindowPictureStream
}

protocol WindowPictureStream: Sendable {
    func stop() async
}
