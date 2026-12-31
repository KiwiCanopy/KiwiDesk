import CoreVideo
import Foundation
import ScreenCaptureKit
import Testing

@testable import KiwiDeskCore

private let w1 = WindowID(1)
private let w2 = WindowID(2)

private func want(
    _ id: WindowID,
    live: Bool = true,
    side: CGFloat = 8
) -> WindowPictures.Want {
    .init(window: id, size: CGSize(width: side, height: side), live: live)
}

private func picture() -> WindowPicture {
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

/// ScreenCaptureKit stood in for: every start waits until the test
/// lets it go, so an act can land inside it.
@MainActor
private final class FakeCapture: WindowPictureBackend {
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
    var holds = false
    var holdsStills = false
    private var held: [WindowID: CheckedContinuation<Void, Never>] = [:]

    var calls: Int { stills.count + starts.count }

    func isHeld(_ id: WindowID) -> Bool { held[id] != nil }
    func release(_ id: WindowID) { held.removeValue(forKey: id)?.resume() }

    @MainActor
    func still(of want: WindowPictures.Want) async -> WindowPicture? {
        stills.append(want.window)
        if holdsStills {
            await withCheckedContinuation { held[want.window] = $0 }
        }
        return picture()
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
}

/// The picture source of the Space overview (#4528): asks for the
/// permission ahead of any capture call, and leaves no stream behind
/// whatever lands inside a start.
@Suite("Window pictures (#4528)", .serialized)
@MainActor
struct WindowPicturesTests {
    private let capture = FakeCapture()

    private func makePictures(granted: Bool = true) -> WindowPictures {
        WindowPictures(
            access: ScreenCaptureAccess(
                isGranted: { granted },
                request: { false }
            ),
            backend: capture
        )
    }

    /// Lets the tasks already queued run.
    private func drain() async {
        for _ in 0..<50 { await Task.yield() }
    }

    @Test("Without the permission nothing is asked of macOS")
    func deniedCallsNothing() async {
        let pictures = makePictures(granted: false)
        var ended = 0
        pictures.onEnded = { ended += 1 }
        pictures.want([want(w1)])
        await drain()
        #expect(capture.calls == 0)
        #expect(ended == 1)
    }

    @Test("A window gets its still, then its stream")
    func stillThenStream() async {
        let pictures = makePictures()
        var seen: [WindowID] = []
        pictures.onPicture = { id, _ in seen.append(id) }
        pictures.want([want(w1)])
        #expect(await pollUntil { capture.running == [w1] })
        #expect(seen == [w1])
        capture.deliver[w1]?(picture())
        #expect(await pollUntil { seen == [w1, w1] })
        pictures.want([])
    }

    @Test("A minimized window gets the still alone")
    func stillOnly() async {
        let pictures = makePictures()
        pictures.want([want(w1, live: false)])
        #expect(await pollUntil { capture.stills == [w1] })
        await drain()
        #expect(capture.starts.isEmpty)
    }

    @Test("A close stops every stream")
    func closeStops() async {
        let pictures = makePictures()
        pictures.want([want(w1), want(w2)])
        #expect(await pollUntil { capture.running.count == 2 })
        pictures.want([])
        #expect(await pollUntil { capture.running.isEmpty })
    }

    @Test("A close inside a start stops it when it returns")
    func closeInsideStart() async {
        let pictures = makePictures()
        capture.holds = true
        pictures.want([want(w1)])
        #expect(await pollUntil { capture.isHeld(w1) })
        pictures.want([])
        capture.release(w1)
        #expect(await pollUntil { capture.stops == [w1] })
        #expect(capture.running.isEmpty)
    }

    @Test("A source let go inside a start leaves no stream")
    func releasedInsideStart() async {
        var pictures: WindowPictures? = makePictures()
        capture.holds = true
        pictures?.want([want(w1)])
        #expect(await pollUntil { capture.isHeld(w1) })
        weak let gone = pictures
        pictures = nil
        #expect(gone == nil)
        capture.release(w1)
        #expect(await pollUntil { capture.stops == [w1] })
    }

    @Test("A source let go stops what runs")
    func releasedWhileRunning() async {
        var pictures: WindowPictures? = makePictures()
        pictures?.want([want(w1)])
        #expect(await pollUntil { capture.running == [w1] })
        await drain()
        pictures = nil
        #expect(await pollUntil { capture.stops == [w1] })
    }

    @Test("Scrolled away and back inside a start, one stream runs")
    func returnInsideStart() async {
        let pictures = makePictures()
        capture.holds = true
        pictures.want([want(w1)])
        #expect(await pollUntil { capture.isHeld(w1) })
        pictures.want([want(w2)])
        pictures.want([want(w1)])
        capture.release(w1)
        #expect(await pollUntil { capture.running == [w1] })
        await drain()
        #expect(capture.starts.filter { $0 == w1 } == [w1])
        #expect(capture.stops.isEmpty)
        pictures.want([])
    }

    @Test("Back after its stream stopped, a window streams again")
    func returnStreamsAgain() async {
        let pictures = makePictures()
        pictures.want([want(w1)])
        #expect(await pollUntil { capture.running == [w1] })
        await drain()
        pictures.want([])
        pictures.want([want(w1)])
        #expect(await pollUntil { capture.starts == [w1, w1] })
        #expect(await pollUntil { capture.running == [w1] })
        // Its last picture still shows, so no second still.
        #expect(capture.stills == [w1])
        pictures.want([])
    }

    @Test("An old stream's late report leaves the new one alone")
    func lateReport() async {
        let pictures = makePictures()
        pictures.want([want(w1)])
        #expect(await pollUntil { capture.running == [w1] })
        await drain()
        pictures.want([])
        pictures.want([want(w1)])
        #expect(await pollUntil { capture.starts == [w1, w1] })
        #expect(await pollUntil { capture.running == [w1] })
        await drain()
        capture.firstStopped[w1]?(.failed)
        await drain()
        pictures.want([])
        #expect(await pollUntil { capture.running.isEmpty })
        #expect(capture.stops == [w1, w1])
    }

    @Test("A window no longer minimized starts to stream")
    func stillThenLive() async {
        let pictures = makePictures()
        pictures.want([want(w1, live: false)])
        #expect(await pollUntil { capture.stills == [w1] })
        await drain()
        pictures.want([want(w1)])
        #expect(await pollUntil { capture.running == [w1] })
        pictures.want([])
    }

    /// The overview's own order: large stills first, then streams
    /// as small as they are drawn.
    @Test("Asked for live inside its still, it streams as asked last")
    func liveInsideStill() async {
        let pictures = makePictures()
        capture.holdsStills = true
        pictures.want([want(w1, live: false, side: 80)])
        #expect(await pollUntil { capture.isHeld(w1) })
        pictures.want([want(w1, side: 20)])
        capture.release(w1)
        #expect(await pollUntil { capture.running == [w1] })
        #expect(capture.sizes == [20])
        pictures.want([])
    }

    @Test("A stream that fails is not tried again")
    func failureStays() async {
        let pictures = makePictures()
        capture.refuses = [w1]
        pictures.want([want(w1)])
        #expect(await pollUntil { capture.starts == [w1] })
        await drain()
        pictures.want([want(w1), want(w2)])
        #expect(await pollUntil { capture.running == [w2] })
        #expect(capture.starts == [w1, w2])
        pictures.want([])
    }

    @Test("Stopped by the user, the opening gets nothing more")
    func userStopEnds() async {
        let pictures = makePictures()
        var ended = 0
        pictures.onEnded = { ended += 1 }
        pictures.want([want(w1), want(w2)])
        #expect(await pollUntil { capture.running.count == 2 })
        await drain()
        capture.stoppedItself[w1]?(.byUser)
        #expect(await pollUntil { capture.stops == [w2] })
        let calls = capture.calls
        pictures.want([want(w1)])
        await drain()
        #expect(capture.calls == calls)
        #expect(ended == 1)
    }

    /// Taken back, the permission ends the opening as a stop does.
    @Test("macOS's own errors are told from a lost stream")
    func stopReasons() {
        let stop = { (code: SCStreamError.Code) in
            WindowPictureStop(SCStreamError(code))
        }
        #expect(stop(.userStopped) == .byUser)
        #expect(stop(.userDeclined) == .byUser)
        #expect(stop(.internalError) == .failed)
        #expect(WindowPictureStop(CancellationError()) == .failed)
    }

    @Test("Only a few starts are under way, in the order asked")
    func startsAreBounded() async {
        let pictures = makePictures()
        capture.holds = true
        let all = (1...6).map { WindowID(UInt32($0)) }
        let first = Array(all.prefix(WindowPictures.startsAtOnce))
        pictures.want(all.map { want($0) })
        #expect(await pollUntil { first.allSatisfy(capture.isHeld) })
        await drain()
        #expect(Set(capture.starts) == Set(first))
        capture.release(first[0])
        #expect(await pollUntil { capture.isHeld(all[first.count]) })
        for id in all { capture.release(id) }
        capture.holds = false
        pictures.want([])
        #expect(await pollUntil { capture.running.isEmpty })
    }

    /// One hand-over is owed however many pictures come before it.
    @Test("A stalled main actor gets the newest picture once")
    func mailboxKeepsTheNewest() {
        let mailbox = WindowPictureMailbox()
        #expect(mailbox.put(picture()))
        #expect(!mailbox.put(picture()))
        #expect(mailbox.take() != nil)
        #expect(mailbox.take() == nil)
        #expect(mailbox.put(picture()))
    }
}
