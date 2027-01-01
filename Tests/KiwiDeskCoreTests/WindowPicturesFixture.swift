import CoreVideo
import Foundation

@testable import KiwiDeskCore

/// ScreenCaptureKit stood in for: every start waits until the test
/// lets it go, so an act can land inside it.
@MainActor
final class FakeCapture: WindowPictureBackend {
    struct Refused: Error {}

    final class Stream: WindowPictureStream {
        let stopped: @Sendable () async -> Void
        init(_ stopped: @escaping @Sendable () async -> Void) {
            self.stopped = stopped
        }
        func stop() async { await stopped() }
    }

    private(set) var stills: [WindowID] = []
    private(set) var starts: [WindowID] = []
    private(set) var sizes: [CGFloat] = []
    private(set) var stops: [WindowID] = []
    /// Running from the system's side: started and not stopped.
    private(set) var running: [WindowID] = []
    var deliver: [WindowID: @Sendable (WindowPicture) -> Void] = [:]
    var stoppedItself: [WindowID: @Sendable (WindowPictureStop) -> Void] =
        [:]
    /// Each window's first start's report, which may come late.
    private(set) var firstStopped:
        [WindowID: @Sendable (WindowPictureStop) -> Void] = [:]
    var refuses: Set<WindowID> = []
    var deniesStills = false
    var holds = false
    var holdsStills = false
    private var held: [WindowID: CheckedContinuation<Void, Never>] = [:]

    var calls: Int { stills.count + starts.count }

    func isHeld(_ id: WindowID) -> Bool { held[id] != nil }
    func release(_ id: WindowID) { held.removeValue(forKey: id)?.resume() }

    @MainActor
    func still(
        of want: WindowPictures.Want
    ) async throws(WindowPicturesDenied) -> WindowPicture? {
        stills.append(want.window)
        if deniesStills { throw WindowPicturesDenied() }
        if holdsStills {
            await withCheckedContinuation { held[want.window] = $0 }
        }
        return Self.picture()
    }

    @MainActor
    func start(
        _ want: WindowPictures.Want,
        deliver: @escaping @Sendable (WindowPicture) -> Void,
        stopped: @escaping @Sendable (WindowPictureStop) -> Void
    ) async throws -> any WindowPictureStream {
        let id = want.window
        starts.append(id)
        sizes.append(want.size.width)
        self.deliver[id] = deliver
        stoppedItself[id] = stopped
        firstStopped[id] = firstStopped[id] ?? stopped
        if holds { await withCheckedContinuation { held[id] = $0 } }
        if refuses.contains(id) { throw Refused() }
        running.append(id)
        return Stream { [weak self] in await self?.stop(id) }
    }

    private func stop(_ id: WindowID) {
        stops.append(id)
        running.removeAll { $0 == id }
    }

    static func picture() -> WindowPicture {
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(
            nil,
            8,
            8,
            kCVPixelFormatType_32BGRA,
            nil,
            &buffer
        )
        return WindowPicture(buffer!)
    }
}
