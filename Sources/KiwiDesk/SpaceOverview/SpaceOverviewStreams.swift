import CoreGraphics
import KiwiDeskCore

/// Which windows the Space overview asks pictures of (#4528): those of
/// the Spaces in view alone, since 30 streams at once took 7 seconds to
/// start on the issue's measurement.
@MainActor
enum SpaceOverviewStreams {
    /// The nearest Spaces first, a Space's windows front to back.
    static func wants(
        spaces: [SpaceOverviewSpace],
        geometry: SpaceOverviewGeometry,
        offset: Double,
        pixelsPerPoint: CGFloat
    ) -> [WindowPictures.Want] {
        let scale = geometry.scale * pixelsPerPoint
        return geometry.inView(at: offset).flatMap {
            index -> [WindowPictures.Want] in
            let space = spaces[index]
            // The row runs past its Space to the screen's edges.
            let side =
                (geometry.screen.width / geometry.scale
                    - space.bounds.width) / 2
            return space.windows.reversed().compactMap {
                window -> WindowPictures.Want? in
                guard let frame = window.frame, !window.isPlate,
                    frame.maxX - space.pan.target > -side,
                    frame.minX - space.pan.target
                        < space.bounds.width + side
                else { return nil }
                return WindowPictures.Want(
                    window: window.id,
                    size: pictureSize(
                        of: window.size,
                        filling: frame.size,
                        scale: scale
                    )
                )
            }
        }
    }

    /// The windows in the hand, whose Space may be out of view.
    static func held(
        _ items: [SpaceOverviewLift.Item],
        pixelsPerPoint: CGFloat
    ) -> [WindowPictures.Want] {
        items.map {
            WindowPictures.Want(
                window: $0.id,
                size: pictureSize(
                    of: $0.window.size,
                    filling: $0.start.size,
                    scale: pixelsPerPoint
                )
            )
        }
    }

    /// The pixels to ask a picture in: the real window's proportions,
    /// since macOS fills any other with empty bands, and large enough
    /// to fill its place, though never past the window itself (#4576).
    static func pictureSize(
        of real: CGSize,
        filling place: CGSize,
        scale: CGFloat
    ) -> CGSize {
        var size = place
        if real.width > 0, real.height > 0 {
            let by = min(
                max(place.width / real.width, place.height / real.height),
                1
            )
            size = CGSize(width: real.width * by, height: real.height * by)
        }
        return CGSize(
            width: (size.width * scale).rounded(),
            height: (size.height * scale).rounded()
        )
    }
}
