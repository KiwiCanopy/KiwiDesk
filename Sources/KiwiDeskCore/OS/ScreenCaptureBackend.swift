import CoreMedia
import ScreenCaptureKit

/// The one user of ScreenCaptureKit (#4528). Its first call may make
/// macOS ask for Screen Recording, so `WindowPictures` asks
/// `ScreenCaptureAccess` first.
actor ScreenCaptureBackend: WindowPictureBackend {
    /// 5 to 10 pictures a second cost little on the issue's
    /// measurement; the display's own rate did.
    static let pictureInterval = CMTime(value: 1, timescale: 8)

    struct NotListed: Error {}

    private var listed: [CGWindowID: SCWindow] = [:]
    private var listing: Task<Void, Never>?

    func still(of want: WindowPictures.Want) async -> WindowPicture? {
        guard let window = await window(want.window) else { return nil }
        let sample = try? await SCScreenshotManager.captureSampleBuffer(
            contentFilter: SCContentFilter(
                desktopIndependentWindow: window
            ),
            configuration: Self.configuration(want)
        )
        return sample?.imageBuffer.map(WindowPicture.init)
    }

    func start(
        _ want: WindowPictures.Want,
        deliver: @escaping @Sendable (WindowPicture) -> Void,
        stopped: @escaping @Sendable (WindowPictureStop) -> Void
    ) async throws -> any WindowPictureStream {
        guard let window = await window(want.window) else {
            throw NotListed()
        }
        let output = ScreenCaptureOutput(deliver: deliver, stopped: stopped)
        let stream = SCStream(
            filter: SCContentFilter(desktopIndependentWindow: window),
            configuration: Self.configuration(want),
            delegate: output
        )
        try stream.addStreamOutput(
            output,
            type: .screen,
            sampleHandlerQueue: output.queue
        )
        do {
            try await stream.startCapture()
        } catch {
            if WindowPictureStop(error) == .byUser { stopped(.byUser) }
            throw error
        }
        return ScreenCaptureStream(stream: stream, output: output)
    }

    /// Listed once for the opening, the first starts sharing one
    /// list, and again for a window that came since.
    private func window(_ id: WindowID) async -> SCWindow? {
        if listed[id.raw] == nil, let listing { await listing.value }
        if listed[id.raw] == nil { await list() }
        return listed[id.raw]
    }

    private func list() async {
        let current = listing ?? Task { await readList() }
        listing = current
        await current.value
    }

    private func readList() async {
        defer { listing = nil }
        let content =
            try? await SCShareableContent.excludingDesktopWindows(
                false,
                onScreenWindowsOnly: false
            )
        for window in content?.windows ?? [] {
            listed[window.windowID] = window
        }
    }

    private static func configuration(
        _ want: WindowPictures.Want
    ) -> SCStreamConfiguration {
        let configuration = SCStreamConfiguration()
        configuration.width = max(1, Int(want.size.width))
        configuration.height = max(1, Int(want.size.height))
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.minimumFrameInterval = pictureInterval
        configuration.showsCursor = false
        configuration.ignoreShadowsSingleWindow = true
        configuration.scalesToFit = true
        // One shown, one waiting for the main actor, two to write.
        configuration.queueDepth = 4
        return configuration
    }
}

extension WindowPictureStop {
    init(_ error: any Error) {
        switch (error as? SCStreamError)?.code {
        case .userStopped, .userDeclined: self = .byUser
        default: self = .failed
        }
    }
}

/// `@unchecked`: `SCStream` takes its calls from any thread.
private struct ScreenCaptureStream: WindowPictureStream, @unchecked Sendable {
    let stream: SCStream
    /// `SCStream` holds its delegate weakly.
    let output: ScreenCaptureOutput

    func stop() async { try? await stream.stopCapture() }
}

private final class ScreenCaptureOutput: NSObject, SCStreamOutput,
    SCStreamDelegate, Sendable
{
    let queue = DispatchQueue(
        label: "com.kiwicanopy.kiwidesk.window-pictures",
        qos: .userInitiated
    )
    private let deliver: @Sendable (WindowPicture) -> Void
    private let stopped: @Sendable (WindowPictureStop) -> Void

    init(
        deliver: @escaping @Sendable (WindowPicture) -> Void,
        stopped: @escaping @Sendable (WindowPictureStop) -> Void
    ) {
        self.deliver = deliver
        self.stopped = stopped
    }

    func stream(
        _ stream: SCStream,
        didOutputSampleBuffer sample: CMSampleBuffer,
        of type: SCStreamOutputType
    ) {
        guard Self.isComplete(sample), let buffer = sample.imageBuffer
        else { return }
        deliver(WindowPicture(buffer))
    }

    func stream(_ stream: SCStream, didStopWithError error: any Error) {
        stopped(WindowPictureStop(error))
    }

    /// An idle or blank sample carries no picture.
    private static func isComplete(_ sample: CMSampleBuffer) -> Bool {
        let attachments =
            CMSampleBufferGetSampleAttachmentsArray(
                sample,
                createIfNecessary: false
            ) as? [[SCStreamFrameInfo: Any]]
        let status = attachments?.first?[.status] as? Int
        return status == SCFrameStatus.complete.rawValue
    }
}
