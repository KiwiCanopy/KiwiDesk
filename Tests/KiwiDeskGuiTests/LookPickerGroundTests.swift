import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The look picker's smooth backdrops (#3965): each is the live
/// drawing without its bands, and the picker draws from them.
///
/// Main-actor spend: about 5 s alone (2026-12-30), every shipped
/// look's backdrop drawn in 8 and in 16 bits.
@Suite("Look picker grounds (#3965)")
@MainActor
struct LookPickerGroundTests {
    private static let geometry = LookPickerGeometry(
        screen: CGSize(width: 432, height: 280),
        menuBar: 10
    )

    /// From macOS 26 the picture must come, whatever the screen: a
    /// drawing that fails reds here rather than skips.
    private nonisolated static var drawsWide: Bool {
        if #available(macOS 26, *) { true } else { false }
    }

    static let shipped = LookCatalog.bundled(
        sizes: [CGSize(width: 1512, height: 982)]
    )

    private static func drawn(_ entry: LookPickerEntry) async -> CGImage? {
        await LookPickerGroundDrawing.draw(
            entry,
            over: TilingSettings(),
            in: geometry,
            scale: 2,
            shade: nil
        )
    }

    /// The share of 8 by 8 blocks whose mean lies over a quarter of a
    /// level from the same drawing in 16 bits. Rounded to 8 bits, a
    /// quarter to a half of them do. A block with a line in it is left
    /// out: two renderers soften one differently, and Kiwi 11 draws
    /// many.
    @Test(
        "every look's backdrop keeps the steps between levels",
        .enabled(if: drawsWide)
    )
    func backdropsAreSmooth() async throws {
        // A saved look has no pattern: its plain colours and the light.
        let entries =
            Self.shipped.map { LookPickerEntry(look: $0, kind: .bundled) }
            + [LookPickerEntry(look: Self.shipped[0], kind: .saved)]
        for entry in entries {
            let name = entry.id
            let renderer = ImageRenderer(
                content: LookPickerBackdropLayer(
                    entry: entry,
                    settings: TilingSettings(),
                    stage: .wallpaper,
                    geometry: Self.geometry
                )
                .frame(width: 432, height: 280)
            )
            renderer.scale = 2
            renderer.isOpaque = true
            let canvas = ScreenCanvas(
                points: Self.geometry.screen,
                scale: 2
            )
            let truth = try #require(
                LookWallpaperDrawing.bitmap(canvas, bits: 16)
            )
            renderer.render(rasterizationScale: 2) { _, draw in
                truth.scaleBy(x: 2, y: 2)
                draw(truth)
            }
            let smooth = try #require(await Self.drawn(entry))
            let live = try #require(renderer.cgImage)
            #expect(smooth.width == 864 && smooth.height == 560)
            let off = try Self.off(smooth, from: truth)
            let before = try Self.off(live, from: truth)
            #expect(off < 0.12, "\(name): \(off)")
            // A flat picture has no steps to keep: none is off live.
            if before > 0.01 || entry.pattern != .kiwiOS09 {
                #expect(
                    off < before * 0.7,
                    "\(name): \(off) of \(before)"
                )
            }
        }
    }

    private static func off(
        _ image: CGImage,
        from truth: CGContext
    ) throws -> Double {
        let canvas = ScreenCanvas(points: geometry.screen, scale: 2)
        let wide = try #require(
            LookWallpaperDrawing.bitmap(canvas, bits: 16)
        )
        let (width, height) = (wide.width, wide.height)
        wide.draw(
            image,
            in: CGRect(x: 0, y: 0, width: width, height: height)
        )
        let a = try #require(wide.data)
            .assumingMemoryBound(to: UInt16.self)
        let b = try #require(truth.data)
            .assumingMemoryBound(to: UInt16.self)
        var (all, blocks, far) = (0, 0, 0)
        for top in stride(from: 0, to: height - 7, by: 8) {
            for left in stride(from: 0, to: width - 7, by: 8) {
                for channel in 0..<3 {
                    var sum = 0
                    var (low, high) = (Int.max, 0)
                    for y in top..<top + 8 {
                        for x in left..<left + 8 {
                            let at = x * 4 + channel
                            sum += Int(a[y * wide.bytesPerRow / 2 + at])
                            let true16 = Int(
                                b[y * truth.bytesPerRow / 2 + at]
                            )
                            sum -= true16
                            low = min(low, true16)
                            high = max(high, true16)
                        }
                    }
                    all += 1
                    guard high - low < 12 * 257 else { continue }
                    blocks += 1
                    if abs(sum) > 64 * 257 / 4 { far += 1 }
                }
            }
        }
        try #require(blocks > all / 2, "\(blocks) of \(all) blocks read")
        return Double(far) / Double(blocks)
    }

    /// A handmade half-float picture between two levels, so the
    /// reading is held where macOS draws none.
    @Test("a half-float picture is read as it is and dithered")
    func halfFloatsAreRead() throws {
        let image = try #require(
            Self.halves(CGColorSpace.extendedSRGB)
        )
        let whole = try #require(LookPickerGroundDrawing.dithered(image))
        let data = try #require(whole.dataProvider?.data as Data?)
        #expect(whole.bitsPerComponent == 8)
        // 0.25 is 63.75 levels: three pixels in four take 64.
        var reds: [UInt8: Int] = [:]
        for y in 0..<16 {
            for x in 0..<16 {
                let at = y * whole.bytesPerRow + x * 4
                reds[data[at], default: 0] += 1
                #expect(data[at + 1] == 0 && data[at + 2] == 255)
            }
        }
        #expect(reds == [63: 64, 64: 192])
        // Another colour space is never read as sRGB.
        let linear = try #require(
            Self.halves(CGColorSpace.extendedLinearSRGB)
        )
        #expect(LookPickerGroundDrawing.dithered(linear) == nil)
    }

    /// 16 x 16 of red 0.25, green 0, blue 1, as IEEE half floats.
    static func halves(_ space: CFString) -> CGImage? {
        let pixel: [UInt16] = [0x3400, 0, 0x3C00, 0x3C00]
        let pixels = (0..<256).flatMap { _ in pixel }
        let data = pixels.withUnsafeBytes { Data($0) } as CFData
        guard let provider = CGDataProvider(data: data),
            let space = CGColorSpace(name: space)
        else { return nil }
        return CGImage(
            width: 16,
            height: 16,
            bitsPerComponent: 16,
            bitsPerPixel: 64,
            bytesPerRow: 128,
            space: space,
            bitmapInfo: CGBitmapInfo(
                rawValue: CGImageAlphaInfo.noneSkipLast.rawValue
                    | CGBitmapInfo.floatComponents.rawValue
                    | CGBitmapInfo.byteOrder16Little.rawValue
            ),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    @Test("the picker draws its backdrop from the ready pictures")
    func pickerWiresThem() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/LookPicker")
        for (file, needles) in [
            "LookPickerView.swift": ["grounds:model.grounds,"],
            "LookPickerController.swift": [
                "grounds:grounds(on:screen)",
                "model?.grounds.stop()model=nil",
            ],
            // The live stage's slices show as stripes in Glass.
            "LookPickerGroundDrawing.swift": ["stage:.wallpaper,"],
            "LookPickerBackdrop.swift": [
                "varstage=LookGround.Stage.backdrop",
                "ground:grounds.image(of:under,over:model.settings)",
                "ground:grounds.image(of:model.selected,over:model.settings)",
                "ifletimage=picture?.image??ground{",
            ],
        ] {
            let source = try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            )
            .filter { !$0.isWhitespace }
            for needle in needles {
                #expect(source.contains(needle), "\(file): \(needle)")
            }
        }
    }
}
