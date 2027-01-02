import AppKit
import Testing

@testable import KiwiDeskCore

/// A tracked window's frame comes out of the traits batch the list
/// read already asked, so it costs no message of its own.
@Suite("Listed window frames")
@MainActor
struct ListedWindowFrameTests {
    private let pid: pid_t = 900_047
    private let ids = [WindowID(47), WindowID(48)]

    /// Reads two fabricated windows, whose own frame read answers
    /// `.zero`, so any other frame came from the batch.
    private func frames(batch: CGRect?) -> [CGRect?] {
        let loop = makeTestCore().eventLoop
        let elements = [
            AXUIElementCreateApplication(900_047),
            AXUIElementCreateApplication(900_048),
        ]
        let (one, first, second) = (elements[0], ids[0], ids[1])
        loop.resolveWindowID = onMain { element in
            CFEqual(element, one) ? first : second
        }
        loop.readFullscreen = { _ in false }
        loop.shadows.traits = { _, id in
            guard let id, let batch else { return nil }
            return WindowTraits(
                id: id,
                hasTitlebarButton: true,
                childCount: 3,
                frame: batch
            )
        }
        let reader = loop.listedWindowReader(
            pid: pid,
            app: AppRef(pid: pid),
            tracked: Set(ids)
        )
        return reader.read(elements, layer: { _ in 0 }).0
            .map { $0.tracked?.frame }
    }

    @Test("the batch's frame is the window's")
    func batchFrame() {
        let frame = CGRect(x: 10, y: 20, width: 300, height: 400)
        #expect(frames(batch: frame) == [frame, frame])
    }

    @Test("a batch without a frame asks the window itself")
    func noBatchFrame() {
        #expect(frames(batch: nil) == [.zero, .zero])
        #expect(frames(batch: .zero) == [.zero, .zero])
    }
}
