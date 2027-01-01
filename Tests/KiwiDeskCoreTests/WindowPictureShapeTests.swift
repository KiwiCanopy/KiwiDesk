import Foundation
import Testing

@testable import KiwiDeskCore

/// A stream keeps the size it started with, so a window of another
/// shape needs a new one (#4576).
@Suite("A window picture's shape (#4576)", .serialized)
@MainActor
struct WindowPictureShapeTests {
    private let capture = FakeCapture()
    private let window = WindowID(1)

    private func makePictures() -> WindowPictures {
        WindowPictures(
            access: ScreenCaptureAccess(
                isGranted: { true },
                request: { false }
            ),
            backend: capture
        )
    }

    private func want(_ width: CGFloat, _ height: CGFloat)
        -> WindowPictures.Want
    {
        .init(window: window, size: CGSize(width: width, height: height))
    }

    private func drain() async {
        for _ in 0..<50 { await Task.yield() }
    }

    @Test("A window of another shape streams anew at its new size")
    func reshaped() async {
        let pictures = makePictures()
        pictures.want([want(800, 500)])
        #expect(await pollUntil { capture.running == [window] })
        await drain()
        pictures.want([want(400, 500)])
        #expect(await pollUntil { capture.sizes == [800, 400] })
        #expect(await pollUntil { capture.running == [window] })
        #expect(capture.stops == [window])
        // Its last picture shows until then.
        #expect(capture.stills == [window])
        pictures.want([])
    }

    @Test("A small change of its shape counts as well")
    func barelyReshaped() async {
        let pictures = makePictures()
        pictures.want([want(800, 500)])
        #expect(await pollUntil { capture.running == [window] })
        await drain()
        pictures.want([want(800, 504)])
        #expect(await pollUntil { capture.stops == [window] })
        #expect(await pollUntil { capture.running == [window] })
        pictures.want([])
    }

    @Test("Twice as large, it streams anew to stay sharp")
    func muchLarger() async {
        let pictures = makePictures()
        pictures.want([want(400, 250)])
        #expect(await pollUntil { capture.running == [window] })
        await drain()
        pictures.want([want(800, 500)])
        #expect(await pollUntil { capture.sizes == [400, 800] })
        #expect(await pollUntil { capture.running == [window] })
        pictures.want([])
    }

    /// The numbers are whole pixels, so equal shapes differ a little.
    @Test(
        "One that grows or shrinks a little keeps its stream",
        arguments: [
            CGSize(width: 800, height: 500), CGSize(width: 1200, height: 750),
            CGSize(width: 533, height: 333), CGSize(width: 267, height: 167),
        ]
    )
    func sameShape(_ size: CGSize) async {
        let pictures = makePictures()
        pictures.want([want(800, 500)])
        #expect(await pollUntil { capture.running == [window] })
        await drain()
        pictures.want([want(size.width, size.height)])
        await drain()
        #expect(capture.starts == [window])
        #expect(capture.stops.isEmpty)
        pictures.want([])
    }

    @Test("Reshaped inside its start, it streams anew as well")
    func insideStart() async {
        let pictures = makePictures()
        capture.holds = true
        pictures.want([want(800, 500)])
        #expect(await pollUntil { capture.isHeld(window) })
        pictures.want([want(400, 500)])
        capture.holds = false
        capture.release(window)
        #expect(await pollUntil { capture.sizes == [800, 400] })
        #expect(await pollUntil { capture.running == [window] })
        pictures.want([])
    }

    @Test("Reshaped while it had its still alone, it goes live")
    func stillBetween() async {
        let pictures = makePictures()
        pictures.want([want(800, 500)])
        #expect(await pollUntil { capture.running == [window] })
        let size = CGSize(width: 400, height: 500)
        pictures.want([.init(window: window, size: size, live: false)])
        #expect(await pollUntil { capture.running.isEmpty })
        await drain()
        pictures.want([want(400, 500)])
        #expect(await pollUntil { capture.running == [window] })
        #expect(capture.sizes == [800, 400])
        pictures.want([])
    }

    @Test("The old stream's late picture is not shown")
    func lateOldPicture() async throws {
        let pictures = makePictures()
        var seen = 0
        pictures.onPicture = { _, _ in seen += 1 }
        pictures.want([want(800, 500)])
        #expect(await pollUntil { capture.running == [window] })
        await drain()
        let old = try #require(capture.deliver[window])
        old(FakeCapture.picture())
        #expect(await pollUntil { seen == 2 })
        pictures.want([want(400, 500)])
        #expect(await pollUntil { capture.sizes == [800, 400] })
        old(FakeCapture.picture())
        await drain()
        #expect(seen == 2)
        capture.deliver[window]?(FakeCapture.picture())
        #expect(await pollUntil { seen == 3 })
        pictures.want([])
    }
}
