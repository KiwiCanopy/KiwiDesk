import AppKit
import CoreVideo
import ImageIO

/// How macOS lays a wallpaper on its screen (#4528).
struct WallpaperFit: Sendable {
    enum Scaling: Sendable, Equatable {
        /// Kept in shape: covering the screen, or whole inside it.
        case fill, fit
        case stretch
        case center
    }

    var scaling: Scaling
    /// Under the picture where it leaves room; solid.
    var color: CGColor?

    init(scaling: Scaling, color: CGColor? = nil) {
        self.scaling = scaling
        self.color = color
    }

    /// A missing scaling keeps the shape, a missing clip is off
    /// (`NSWorkspace.DesktopImageOptionKey`).
    init(_ options: [NSWorkspace.DesktopImageOptionKey: Any]) {
        let raw = (options[.imageScaling] as? NSNumber)?.uintValue
        let clips = (options[.allowClipping] as? NSNumber)?.boolValue
        scaling =
            switch raw.flatMap(NSImageScaling.init) {
            case .scaleAxesIndependently: .stretch
            case .scaleNone: .center
            default: clips == true ? .fill : .fit
            }
        color =
            (options[.fillColor] as? NSColor)?
            .withAlphaComponent(1).cgColor
    }

    /// Where a picture of `size` goes on `canvas`. Nil for a centred
    /// one, whose size on screen macOS does not say.
    func rect(of size: CGSize, on canvas: CGSize) -> CGRect? {
        guard size.width > 0, size.height > 0 else { return nil }
        let across = canvas.width / size.width
        let down = canvas.height / size.height
        let scale: CGFloat
        switch scaling {
        case .center: return nil
        case .stretch: return CGRect(origin: .zero, size: canvas)
        case .fill: scale = max(across, down)
        case .fit: scale = min(across, down)
        }
        let drawn = CGSize(
            width: size.width * scale,
            height: size.height * scale
        )
        return CGRect(
            x: (canvas.width - drawn.width) / 2,
            y: (canvas.height - drawn.height) / 2,
            width: drawn.width,
            height: drawn.height
        )
    }
}

extension WindowPicture {
    /// The picture in `file` as `canvas` shows it, nil where it cannot
    /// be read. Decodes the file: never on the main actor.
    static func wallpaper(
        in file: URL,
        fit: WallpaperFit,
        canvas: CGSize
    ) -> WindowPicture? {
        guard
            let source = CGImageSourceCreateWithURL(file as CFURL, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(
                source,
                CGImageSourceGetPrimaryImageIndex(source),
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    // Room for a picture cut at two sides.
                    kCGImageSourceThumbnailMaxPixelSize:
                        max(canvas.width, canvas.height) * 2,
                ] as CFDictionary
            ),
            let rect = fit.rect(
                of: CGSize(width: image.width, height: image.height),
                on: canvas
            )
        else { return nil }
        return drawn(on: canvas) { context in
            context.setFillColor(fit.color ?? .black)
            context.fill(CGRect(origin: .zero, size: canvas))
            context.interpolationQuality = .high
            context.draw(image, in: rect)
        }
    }

    private static func drawn(
        on canvas: CGSize,
        _ draw: (CGContext) -> Void
    ) -> WindowPicture? {
        var made: CVPixelBuffer?
        CVPixelBufferCreate(
            nil,
            Int(canvas.width),
            Int(canvas.height),
            kCVPixelFormatType_32BGRA,
            [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary,
            &made
        )
        guard let buffer = made else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard
            let context = CGContext(
                data: CVPixelBufferGetBaseAddress(buffer),
                width: Int(canvas.width),
                height: Int(canvas.height),
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                    | CGBitmapInfo.byteOrder32Little.rawValue
            )
        else { return nil }
        draw(context)
        return WindowPicture(buffer)
    }
}

extension WallpaperMachineCopies {
    /// The file behind `url` where opening it cannot make macOS ask
    /// for a folder: KiwiDesk's own copy, and no link, which could
    /// lead into one. Any other URL is judged by its text alone.
    func readable(_ url: URL) -> URL? {
        guard let name = libraryName(of: url) else { return nil }
        let file = self.url(of: name)
        let kind = try? FileManager.default
            .attributesOfItem(atPath: file.path)[.type]
        return kind as? FileAttributeType == .typeRegular ? file : nil
    }
}

extension KiwiCore {
    /// `display`'s wallpaper read from its file, for a Space overview
    /// without window pictures (#4528). Nil at once, with nothing
    /// opened, where the file is not KiwiDesk's own copy.
    public func wallpaperPicture(
        on display: DisplayID
    ) -> Task<WindowPicture?, Never>? {
        let seams = lookWallpaperSeams
        guard screenShowsUserSpace(on: display),
            let file = seams.desk.current(display)
                .flatMap(wallpaperCopies.readable),
            let fit = seams.desk.fit(display),
            let canvas = seams.canvas(display)?.pixels
        else { return nil }
        let read = seams.read
        return Task.detached(priority: .userInitiated) {
            read(file, fit, canvas)
        }
    }
}
