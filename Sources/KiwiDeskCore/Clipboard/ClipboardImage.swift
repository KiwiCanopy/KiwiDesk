import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The image work of a capture (#4167): a TIFF becomes a PNG, any
/// other image stays as copied, and each gets a small preview.
enum ClipboardImage {
    /// The preview's longer side, in pixels.
    static let previewSide = 256

    /// The type to take from those on offer: an image as its app
    /// made it, an animated one first, and a TIFF only alone, since
    /// macOS offers one beside most images.
    static func pick(from types: [String]) -> String? {
        let images = types.filter {
            UTType($0)?.conforms(to: .image) == true
        }
        return images.first { $0 == UTType.gif.identifier }
            ?? images.first { $0 != UTType.tiff.identifier }
            ?? images.first
    }

    /// The content to keep for `data`, nil where it is no image.
    static func content(_ data: Data, type: String) -> ClipboardCopy.Content? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            CGImageSourceGetCount(source) > 0
        else { return nil }
        let preview = preview(of: source)
        guard type == UTType.tiff.identifier else {
            return .image(data, type: type, preview: preview)
        }
        guard
            let png = png({ destination in
                CGImageDestinationAddImageFromSource(
                    destination,
                    source,
                    0,
                    nil
                )
            })
        else { return nil }
        return .image(png, type: UTType.png.identifier, preview: preview)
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
