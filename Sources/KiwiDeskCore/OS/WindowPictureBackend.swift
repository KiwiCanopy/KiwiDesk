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

    /// Pixels.
    public var size: CGSize {
        CGSize(
            width: CVPixelBufferGetWidth(buffer),
            height: CVPixelBufferGetHeight(buffer)
        )
    }
}

/// Why a stream stopped on its own.
enum WindowPictureStop: Sendable, Equatable {
    /// The user ended the capture from macOS.
    case byUser
    /// macOS refuses it: the permission is gone.
    case denied
    case failed
}

/// What `WindowPictures` needs from macOS; the seam its suite fakes.
protocol WindowPictureBackend: Sendable {
    /// Nil where the window cannot be read. Throws where macOS
    /// refuses every picture.
    func still(
        of want: WindowPictures.Want
    ) async throws(WindowPicturesDenied) -> WindowPicture?
    /// Throws where the stream does not start. `deliver` and
    /// `stopped` may be called on any thread, before this returns
    /// included.
    func start(
        _ want: WindowPictures.Want,
        deliver: @escaping @Sendable (WindowPicture) -> Void,
        stopped: @escaping @Sendable (WindowPictureStop) -> Void
    ) async throws -> any WindowPictureStream
}

/// macOS refuses pictures, whatever its check says (#4528).
struct WindowPicturesDenied: Error {}

protocol WindowPictureStream: Sendable {
    func stop() async
}
