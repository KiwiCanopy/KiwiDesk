import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The image work of a capture (#4167): a TIFF becomes a PNG where
/// that loses nothing, any other image stays as copied, and each
/// gets a small preview.
enum ClipboardImage {
    /// The preview's longer side, in pixels.
    static let previewSide = 256

    /// The image types on offer, best first: a GIF, which may be
    /// animated, then as its app made it, and a TIFF last, since
    /// macOS offers one beside most images. The first that opens is
    /// taken: ImageIO opens no SVG, though it is an image type.
    static func ranked(_ types: [String]) -> [String] {
        func rank(_ type: String) -> Int {
            switch type {
            case UTType.gif.identifier: return 0
            case UTType.tiff.identifier: return 2
            default: return 1
            }
        }
        return types.filter { UTType($0)?.conforms(to: .image) == true }
            .enumerated()
            .sorted {
                (rank($0.element), $0.offset)
                    < (rank($1.element), $1.offset)
            }
            .map(\.element)
    }

    /// The content to keep for `data`, nil where it is no image.
    static func content(_ data: Data, type: String) -> ClipboardCopy.Content? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            CGImageSourceGetCount(source) > 0
        else { return nil }
        let preview = preview(of: source)
        guard type == UTType.tiff.identifier, survivesPNG(source),
            let png = png({
                CGImageDestinationAddImageFromSource($0, source, 0, nil)
            })
        else { return .image(data, type: type, preview: preview) }
        return .image(png, type: UTType.png.identifier, preview: preview)
    }

    /// Whether a PNG holds all of a TIFF: one page, RGB or gray, and
    /// whole numbers of at most 16 bits. ImageIO turns any other
    /// into one that differs (macOS 27.3, 2026-12-23), so it stays.
    private static func survivesPNG(_ source: CGImageSource) -> Bool {
        guard CGImageSourceGetCount(source) == 1,
            let facts = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [CFString: Any],
            let model = facts[kCGImagePropertyColorModel] as? String,
            let depth = facts[kCGImagePropertyDepth] as? Int
        else { return false }
        let models = [
            kCGImagePropertyColorModelRGB, kCGImagePropertyColorModelGray,
        ].map { $0 as String }
        return models.contains(model) && depth <= 16
            && facts[kCGImagePropertyIsFloat] as? Bool != true
    }

    private static func preview(of source: CGImageSource) -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: previewSide,
        ]
        guard
            let image = CGImageSourceCreateThumbnailAtIndex(
                source,
                0,
                options as CFDictionary
            )
        else { return nil }
        return png {
            CGImageDestinationAddImage($0, image, nil)
        }
    }

    private static func png(
        _ add: (CGImageDestination) -> Void
    ) -> Data? {
        let data = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(
                data,
                UTType.png.identifier as CFString,
                1,
                nil
            )
        else { return nil }
        add(destination)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
