import Accelerate
import CoreGraphics
import KiwiDeskCore
import SwiftUI

/// A backdrop drawn once as a smooth picture (#3965): a live drawing
/// is rounded to 8 bits a channel, which shows as bands across a
/// screen, so it is drawn in 16 and dithered.
enum LookPickerGroundDrawing {
    /// What the caption needs over `entry`'s backdrop (#3976), read
    /// from a half-size drawing. The main actor draws; what it returns
    /// reads the pixels.
    @MainActor static func shade(
        _ entry: LookPickerEntry,
        over settings: TilingSettings,
        in geometry: LookPickerGeometry
    ) -> @Sendable () -> LookCaptionShade? {
        let renderer = ImageRenderer(
            content: LookPickerBackdropLayer(
                entry: entry,
                settings: settings,
                geometry: geometry
            )
            .frame(
                width: geometry.screen.width,
                height: geometry.screen.height
            )
        )
        renderer.scale = 0.5
        renderer.isOpaque = true
        let image = renderer.cgImage
        let seat = LookCaptionSeat(
            geometry,
            hasButton: entry.ownWallpaper != nil
        )
        // Its colour, like its card's, is the drawing's own: Kiwi 11's
        // mean lies so near the limit that it turned with the screen.
        let onLight = entry.pattern?.isLight
        return {
            image.flatMap {
                LookCaptionShade.measured($0, in: seat, onLight: onLight)
            }
        }
    }

    /// `entry`'s backdrop, shades included, at the screen's pixels.
    /// The main actor only lays it out, 1-3 ms; the pixels are drawn
    /// and dithered off it, under 100 ms. Nil before macOS 26, or
    /// where macOS draws no 16 bits: the live drawing stays.
    @MainActor static func draw(
        _ entry: LookPickerEntry,
        over settings: TilingSettings,
        in geometry: LookPickerGeometry,
        scale: CGFloat,
        shade: LookCaptionShade?
    ) async -> CGImage? {
        guard #available(macOS 26, *) else { return nil }
        let renderer = ImageRenderer(
            content: LookPickerBackdropLayer(
                entry: entry,
                settings: settings,
                // Glass's fine slices, too many for a live drawing.
                stage: .wallpaper,
                geometry: geometry
            )
            .frame(
                width: geometry.screen.width,
                height: geometry.screen.height
            )
        )
        renderer.scale = scale
        renderer.isOpaque = true
        // The one way to 16 bits that blends as the screen does: the
        // linear colour modes blend in linear light, other colours.
        // One opaque speck of a named colour (`Color.red`, `.primary`;
        // not black or white) turns the whole drawing to 8 bits.
        renderer.allowedDynamicRange = .constrainedHigh
        guard let wide = renderer.cgImage else { return nil }
        let seat = LookCaptionSeat(
            geometry,
            hasButton: entry.ownWallpaper != nil
        )
        return await Task.detached(priority: .userInitiated) {
            dithered(wide).map { shade?.baked(into: $0, in: seat) ?? $0 }
        }.value
    }

    /// `wide`, opaque half-float sRGB, dithered to 8 bits. Read from
    /// its own bytes: drawn into a bitmap, Core Graphics tone-maps its
    /// headroom and changes the colours. Nil for any other format.
    static func dithered(_ wide: CGImage) -> CGImage? {
        let info = wide.bitmapInfo
        let last: [CGImageAlphaInfo] = [
            .noneSkipLast, .premultipliedLast, .last,
        ]
        guard wide.bitsPerComponent == 16, wide.bitsPerPixel == 64,
            info.contains(.floatComponents),
            info.intersection(.byteOrderMask) == .byteOrder16Little,
            last.contains(wide.alphaInfo),
            wide.colorSpace?.name == CGColorSpace.extendedSRGB,
            let data = wide.dataProvider?.data,
            let bytes = CFDataGetBytePtr(data),
            CFDataGetLength(data) >= wide.bytesPerRow * wide.height,
            let whole = LookWallpaperDrawing.bitmap(
                ScreenCanvas(
                    points: CGSize(width: wide.width, height: wide.height),
                    scale: 1
                ),
                bits: 8
            ),
            let target = whole.data?.assumingMemoryBound(to: UInt8.self)
        else { return nil }
        let count = wide.width * 4
        var row = [Float](repeating: 0, count: count)
        // `bytes` points into `data`, which nothing else keeps.
        return withExtendedLifetime(data) {
            for y in 0..<wide.height {
                guard
                    widen(bytes + y * wide.bytesPerRow, into: &row, count)
                else { return nil }
                LookWallpaperDither.copy(
                    row,
                    into: target + y * whole.bytesPerRow,
                    line: y
                )
            }
            return whole.makeImage()
        }
    }

    /// Half floats to floats; `Float16` does not exist on an Intel Mac.
    private static func widen(
        _ bytes: UnsafePointer<UInt8>,
        into row: inout [Float],
        _ count: Int
    ) -> Bool {
        row.withUnsafeMutableBytes { floats in
            var source = vImage_Buffer(
                data: UnsafeMutableRawPointer(mutating: bytes),
                height: 1,
                width: vImagePixelCount(count),
                rowBytes: count * 2
            )
            var target = vImage_Buffer(
                data: floats.baseAddress,
                height: 1,
                width: vImagePixelCount(count),
                rowBytes: count * 4
            )
            return vImageConvert_Planar16FtoPlanarF(&source, &target, 0)
                == kvImageNoError
        }
    }
}
