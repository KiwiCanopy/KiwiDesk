import AppKit
import Testing

@testable import KiwiDesk

/// `LookRingProbe` ▸ `changed` and `worstGap` pass over equal rows and
/// must still see one pixel anywhere in the others (#4478).
@Suite("Changed pixels are found (#4478)")
@MainActor
struct LookRingProbeChangesTests {
    /// Black, with `lit` set to a level in one channel. Its rows are
    /// longer than their pixels.
    private static func bitmap(
        _ lit: [(x: Int, y: Int, channel: Int, level: UInt8)] = []
    ) throws -> NSBitmapImageRep {
        let rep = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: 30,
                pixelsHigh: 6,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 128,
                bitsPerPixel: 32
            )
        )
        let data = try #require(rep.bitmapData)
        memset(data, 0, 128 * 6)
        for at in lit {
            data[at.y * 128 + at.x * 4 + at.channel] = at.level
        }
        return rep
    }

    @Test("a pixel past the levels is found in each corner and channel")
    func changedFindsEach() throws {
        let plain = try Self.bitmap()
        let lit = try Self.bitmap([
            (0, 0, 0, 5), (29, 0, 1, 5), (7, 3, 2, 5), (29, 5, 0, 5),
        ])
        let wanted = [
            CGPoint(x: 0, y: 0), CGPoint(x: 29, y: 0),
            CGPoint(x: 7, y: 3), CGPoint(x: 29, y: 5),
        ]
        #expect(LookRingProbe.changed(plain, lit, past: 4) == wanted)
        #expect(LookRingProbe.changed(lit, plain, past: 4) == wanted)
        #expect(LookRingProbe.changed(plain, lit, past: 5).isEmpty)
        #expect(LookRingProbe.changed(plain, plain, past: 0).isEmpty)
    }

    @Test("the worst gap is found past the first block and at the end")
    func worstGapFindsEach() {
        let plain = Data(count: 10_000)
        for at in [0, 4_095, 4_096, 9_999] {
            var lit = plain
            lit[at] = 9
            #expect(LookRingProbe.worstGap(plain, lit) == 9, "\(at)")
            #expect(LookRingProbe.worstGap(lit, plain) == 9, "\(at)")
        }
        #expect(LookRingProbe.worstGap(plain, plain) == 0)
    }
}
