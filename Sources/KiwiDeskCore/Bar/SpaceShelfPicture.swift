import AppKit

/// One bar of a Space in the Space overview, as a still picture
/// (#4528): live views of every Space's bars halve the opening's
/// frames, glass or not. Equal where nothing it was drawn from moved.
public struct SpaceShelfPicture: Equatable {
    public let image: CGImage
    /// Where `image` lies, from the top left of the Space's area.
    public let frame: CGRect
    /// The bar's plate in the same coordinates.
    public let plate: CGRect
    /// The plate's corners; nil where the bar stands in boxes and
    /// `plate` is the span of those.
    public let radius: CGFloat?
    let key: Key

    /// Everything a draw reads.
    struct Key: Equatable {
        let shelf: HostedShelfView.Shelf
        let bounds: CGRect
        let environment: BarDrawEnvironment
        let scale: CGFloat
        let appearance: NSAppearance.Name
    }

    public static func == (one: Self, other: Self) -> Bool {
        one.key == other.key
    }
}

extension SpaceShelf {
    /// How many bars there are to picture.
    public var count: Int { shelves.count }

    /// Draws one bar at `scale` pixels a point, or takes the picture
    /// among `old` that is the same: a draw costs half a frame. Nil
    /// where the bar has nothing to show.
    @MainActor
    public func picture(
        _ index: Int,
        scale: CGFloat,
        appearance: NSAppearance,
        among old: [SpaceShelfPicture]
    ) -> SpaceShelfPicture? {
        let key = SpaceShelfPicture.Key(
            shelf: shelves[index],
            bounds: bounds,
            environment: .current,
            scale: scale,
            appearance: appearance.name
        )
        if let same = old.first(where: { $0.key == key }) { return same }
        let view = HostedShelfView(screen: bounds)
        // No window gives the view or its layers' colours one.
        view.appearance = appearance
        var made: SpaceShelfPicture?
        appearance.performAsCurrentDrawingAppearance {
            MainActor.assumeIsolated {
                view.draw([key.shelf])
                view.layoutSubtreeIfNeeded()
                made = view.picture(key)
            }
        }
        return made
    }
}

extension HostedShelfView {
    /// What a rim or a badge may stand out of its plate.
    private static let margin: CGFloat = 4

    /// The one shelf that stands here.
    fileprivate func picture(
        _ key: SpaceShelfPicture.Key
    ) -> SpaceShelfPicture? {
        guard let shelf = shelves.first, let drawn = shelf.drawn else {
            return nil
        }
        let origin = shelf.root.frame.origin
        let plate = shelf.restRoom.offsetBy(dx: origin.x, dy: origin.y)
        let part = plate.insetBy(dx: -Self.margin, dy: -Self.margin)
            .integral
        // Tagged before it is drawn into, or a wide-gamut screen
        // shows the colours too strong.
        guard !plate.isEmpty,
            let bitmap = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: Int((part.width * key.scale).rounded(.up)),
                pixelsHigh: Int((part.height * key.scale).rounded(.up)),
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )?.retagging(with: .sRGB)
        else { return nil }
        bitmap.size = part.size
        cacheDisplay(in: part, to: bitmap)
        return bitmap.cgImage.map {
            SpaceShelfPicture(
                image: $0,
                frame: part,
                plate: plate,
                radius: drawn.shelf.drawsPlate
                    ? shelf.revealPlate?.radius : nil,
                key: key
            )
        }
    }
}
