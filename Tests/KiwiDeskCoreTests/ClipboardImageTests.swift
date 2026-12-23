import CoreGraphics
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import KiwiDeskCore

/// A TIFF becomes a PNG only where that loses nothing (#4167).
@Suite("Clipboard TIFF conversion (#4167)")
struct ClipboardImageTests {
    /// A picture whose pixels all differ, at 8, 16 or 32 (float)
    /// bits a component.
    private func picture(
        bits: Int,
        space: CGColorSpace = CGColorSpaceCreateDeviceRGB(),
        alpha: CGImageAlphaInfo = .premultipliedLast
    ) throws -> CGImage {
        let isFloat = bits == 32
        var info = alpha.rawValue
        if bits == 16 { info |= CGBitmapInfo.byteOrder16Little.rawValue }
        if isFloat {
            info |=
                CGBitmapInfo.byteOrder32Little.rawValue
                | CGBitmapInfo.floatComponents.rawValue
        }
        let context = try #require(
            CGContext(
                data: nil,
                width: 16,
                height: 16,
                bitsPerComponent: bits,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: info
            )
        )
        let parts = space.numberOfComponents
        for y in 0..<16 {
            for x in 0..<16 {
                var color = [CGFloat](
                    repeating: CGFloat(x) / 17 + 0.001,
                    count: parts
                )
                color[0] = CGFloat(y) / 17
                color.append(alpha == .none ? 1 : CGFloat(x + 1) / 16)
                context.setFillColor(
                    try #require(
                        CGColor(colorSpace: space, components: color)
                    )
                )
                context.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        return try #require(context.makeImage())
    }

    private func tiff(_ pages: [CGImage]) throws -> Data {
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(
                data,
                UTType.tiff.identifier as CFString,
                pages.count,
                nil
            )
        )
        for page in pages {
            CGImageDestinationAddImage(destination, page, nil)
        }
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func kept(_ data: Data) throws -> (data: Data, type: String) {
        guard
            case .image(let kept, let type, let preview)? =
                ClipboardImage.content(data, type: UTType.tiff.identifier)
        else {
            throw CocoaError(.fileReadCorruptFile)
        }
        #expect(preview != nil)
        return (kept, type)
    }

    /// Every pixel's bytes, drawn at the picture's own depth: a PNG
    /// stores its alpha apart, so a deeper drawing shows a rounding
    /// the picture itself never had.
    private func pixels(_ data: Data, bits: Int) throws -> [UInt8] {
        let source = try #require(
            CGImageSourceCreateWithData(data as CFData, nil)
        )
        let image = try #require(
            CGImageSourceCreateImageAtIndex(source, 0, nil)
        )
        var out = [UInt8](
            repeating: 0,
            count: image.width * image.height * bits / 2
        )
        let drawn = out.withUnsafeMutableBytes { bytes in
            let context = CGContext(
                data: bytes.baseAddress,
                width: image.width,
                height: image.height,
                bitsPerComponent: bits,
                bytesPerRow: image.width * bits / 2,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
            context?.draw(
                image,
                in: CGRect(
                    x: 0,
                    y: 0,
                    width: image.width,
                    height: image.height
                )
            )
            return context != nil
        }
        #expect(drawn)
        return out
    }

    @Test(
        "A plain TIFF becomes a PNG with the same pixels",
        arguments: [8, 16]
    )
    func same(bits: Int) throws {
        let original = try tiff([picture(bits: bits)])
        let png = try kept(original)
        #expect(png.type == UTType.png.identifier)
        #expect(png.data.starts(with: [0x89, 0x50, 0x4E, 0x47]))
        let (before, after) = (
            try pixels(original, bits: bits), try pixels(png.data, bits: bits)
        )
        #expect(before == after)
        #expect(Set(before).count > 16)
    }

    @Test("A TIFF a PNG cannot hold stays as copied")
    func stays() throws {
        let page = try picture(bits: 8)
        let cmyk = try picture(
            bits: 8,
            space: CGColorSpaceCreateDeviceCMYK(),
            alpha: .none
        )
        for original in [
            try tiff([page, page]), try tiff([cmyk]),
            try tiff([picture(bits: 32)]),
        ] {
            let same = try kept(original)
            #expect(same.type == UTType.tiff.identifier)
            #expect(same.data == original)
        }
    }

    @Test("What is no image is not kept")
    func noImage() {
        #expect(
            ClipboardImage.content(
                Data("kiwi".utf8),
                type: UTType.tiff.identifier
            ) == nil
        )
    }
}
