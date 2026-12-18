import CoreGraphics
import KiwiDeskCore

/// A look's wallpaper decoded for drawing, with the one answer to
/// whether it is light (#3925): what stands over it, the picker's card
/// and a tile's side windows, takes its ink from here. The picker's
/// caption has its own in `caption`.
struct LookPicture: Equatable, Sendable {
    let image: CGImage
    private(set) var isLight: Bool
    /// The shade already in `image` for the look picker's caption
    /// (#3976); nil for a tile's picture.
    var caption: LookCaptionShade?

    /// `aspect` is the shape the picture fills, width by height.
    init(_ image: CGImage, filling aspect: CGFloat) {
        self.image = image
        isLight =
            Self.luminance(image, filling: aspect)
            .map { $0 > Self.lightest } ?? false
    }

    /// For the look picker: its caption's shade measured on `image` and
    /// drawn into it. `onLight` is a shipped drawing's own answer.
    init(
        _ image: CGImage,
        behind seat: LookCaptionSeat,
        onLight: Bool? = nil
    ) {
        let plain = LookPicture(
            image,
            filling: seat.screen.width / max(seat.screen.height, 1)
        )
        let shade = LookCaptionShade.measured(
            image,
            in: seat,
            onLight: onLight
        )
        self.image = shade?.baked(into: image, in: seat) ?? image
        isLight = shade?.onLight ?? plain.isLight
        caption = shade
    }

    /// This picture with a shipped drawing's authored answer, as the
    /// picker takes it (#3976): a drawing's measured mean can sit on
    /// `lightest` and flip with the canvas (#3927).
    func authored(_ wallpaper: LookWallpaper?) -> LookPicture {
        guard case .drawn(let look, _)? = wallpaper,
            let light = LookPattern(rawValue: look)?.isLight
        else { return self }
        var picture = self
        picture.isLight = light
        return picture
    }

    /// The luminance above which white ink falls under 3:1, WCAG's
    /// floor for large text: 1.05 / 3 - 0.05.
    static let lightest = 0.3

    /// The part a tile's answer is read from, about where the picker's
    /// caption stands; the picker itself reads `LookCaptionSeat`.
    static let band = CGRect(x: 0.25, y: 0.75, width: 0.5, height: 0.17)

    /// The mean WCAG luminance of `band` once the picture fills
    /// `aspect`, centred, as the views crop it.
    static func luminance(
        _ image: CGImage,
        filling aspect: CGFloat
    ) -> Double? {
        let size = CGSize(width: image.width, height: image.height)
        guard size.width > 0, size.height > 0, aspect > 0 else { return nil }
        let shown = CGSize(
            width: min(size.width, size.height * aspect),
            height: min(size.height, size.width / aspect)
        )
        let rect = CGRect(
            x: (size.width - shown.width) / 2 + shown.width * band.minX,
            y: (size.height - shown.height) / 2 + shown.height * band.minY,
            width: shown.width * band.width,
            height: shown.height * band.height
        )
        guard let crop = image.cropping(to: rect),
            let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        var pixels = [UInt8](repeating: 0, count: Self.grid * Self.grid * 4)
        let drew = pixels.withUnsafeMutableBytes { bytes in
            guard
                let context = CGContext(
                    data: bytes.baseAddress,
                    width: Self.grid,
                    height: Self.grid,
                    bitsPerComponent: 8,
                    bytesPerRow: Self.grid * 4,
                    space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )
            else { return false }
            context.interpolationQuality = .medium
            context.draw(
                crop,
                in: CGRect(x: 0, y: 0, width: Self.grid, height: Self.grid)
            )
            return true
        }
        guard drew else { return nil }
        let sum = stride(from: 0, to: pixels.count, by: 4).reduce(0.0) {
            $0
                + ColorVision.luminance(
                    red: Double(pixels[$1]) / 255,
                    green: Double(pixels[$1 + 1]) / 255,
                    blue: Double(pixels[$1 + 2]) / 255
                )
        }
        return sum / Double(Self.grid * Self.grid)
    }

    /// The samples a side the band is averaged from.
    private static let grid = 16
}
