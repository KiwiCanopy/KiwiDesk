import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The look picker's smooth backdrops (#3965): each is the live
/// drawing without its bands, and the picker draws from them.
@Suite("Look picker grounds (#3965)")
@MainActor
struct LookPickerGroundTests {
    private static let geometry = LookPickerGeometry(
        screen: CGSize(width: 432, height: 280),
        menuBar: 10
    )

    /// Whether macOS draws 16 bits here, asked without the code under
    /// test, so a drawing that fails reds rather than skips.
    private static func drawsWide() -> Bool {
        guard #available(macOS 26, *) else { return false }
        let renderer = ImageRenderer(
            content: Color.red.frame(width: 8, height: 8)
        )
        renderer.allowedDynamicRange = .constrainedHigh
        return renderer.cgImage?.bitsPerComponent == 16
    }

    static let shipped = LookCatalog.bundled(
        sizes: [CGSize(width: 1512, height: 982)]
    )

    private static func drawn(_ look: ShelfLook) async -> CGImage? {
        await LookPickerGroundDrawing.draw(
            LookPickerEntry(look: look, kind: .bundled),
            over: TilingSettings(),
            in: geometry,
            scale: 2
        )
    }

    /// The share of 8 by 8 blocks whose mean lies over a quarter of a
    /// level from the same drawing in 16 bits. Rounded to 8 bits, a
    /// quarter to a half of them do; dithered, a few at the lines,
    /// which two renderers soften differently.
    @Test(
        "every shipped look's backdrop keeps the steps between levels",
        .enabled { await MainActor.run { drawsWide() } }
    )
    func backdropsAreSmooth() async throws {
        for look in Self.shipped {
            let renderer = ImageRenderer(
                content: LookPickerBackdropLayer(
                    entry: LookPickerEntry(look: look, kind: .bundled),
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
            let smooth = try #require(await Self.drawn(look))
            let live = try #require(renderer.cgImage)
            #expect(smooth.width == 864 && smooth.height == 560)
            let off = try Self.off(smooth, from: truth)
            let before = try Self.off(live, from: truth)
            #expect(off < 0.12, "\(look.name): \(off)")
            #expect(off < before * 0.7, "\(look.name): \(off) of \(before)")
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
        var (blocks, far) = (0, 0)
        for top in stride(from: 0, to: height - 7, by: 8) {
            for left in stride(from: 0, to: width - 7, by: 8) {
                for channel in 0..<3 {
                    var sum = 0
                    for y in top..<top + 8 {
                        for x in left..<left + 8 {
                            let at = x * 4 + channel
                            sum += Int(a[y * wide.bytesPerRow / 2 + at])
                            sum -= Int(b[y * truth.bytesPerRow / 2 + at])
                        }
                    }
                    blocks += 1
                    if abs(sum) > 64 * 257 / 4 { far += 1 }
                }
            }
        }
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
