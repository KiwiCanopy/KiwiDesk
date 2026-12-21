import Foundation
import Testing

/// The leave fade's order against the plate's (#2417, borders-vision.md ▸
/// KiwiVision): `sync` starts the fade through the one
/// `fadeLeaving` before it orders the plate, and `fadeLeaving`
/// commits the fade's masks first — or the order lands ahead of the
/// mask and the window focus left is covered whole for a frame. No
/// headless suite sees that frame, so its shape is held here.
@Suite("KiwiVision leave fade seam")
struct VisionLeaveFadeSeamTests {
    @Test("sync starts the fade before it orders the plate")
    func fadePrecedesTheOrder() throws {
        let body = try SourceScan.functionBody(
            of: "sync",
            in: "VisionManager.swift",
            under: "Vision"
        )
        let fade = try #require(body.range(of: "fadeLeaving("))
        let order = try #require(body.range(of: "order(plate,"))
        #expect(fade.lowerBound < order.lowerBound)
    }

    /// A window the order puts under the plate with its hole not yet
    /// there is covered whole for a frame, fade or none (#2446).
    @Test("sync commits a changed mask before it orders the plate")
    func maskPrecedesTheOrder() throws {
        let body = try SourceScan.functionBody(
            of: "sync",
            in: "VisionManager.swift",
            under: "Vision"
        )
        let reshape = try #require(body.range(of: "reshape(plate,"))
        let flush = try #require(
            body.range(
                of: "if reshaped, plate.isShown { CATransaction.flush() }"
            )
        )
        let order = try #require(body.range(of: "order(plate,"))
        #expect(reshape.lowerBound < flush.lowerBound)
        #expect(flush.lowerBound < order.lowerBound)
    }

    @Test("fadeLeaving commits the mask once, and only it starts one")
    func fadeLeavingFlushes() throws {
        let body = try SourceScan.functionBody(
            of: "fadeLeaving",
            in: "VisionManager+Fade.swift",
            under: "Vision"
        )
        let flushes = body.components(separatedBy: "CATransaction.flush()")
        #expect(flushes.count == 2)
        let fade = try #require(body.range(of: ".fadeIn("))
        let flush = try #require(body.range(of: "CATransaction.flush()"))
        #expect(fade.lowerBound < flush.lowerBound)
        let manager = try SourceScan.functionBody(
            of: "sync",
            in: "VisionManager.swift",
            under: "Vision"
        )
        #expect(!manager.contains(".fadeIn("))
    }
}
