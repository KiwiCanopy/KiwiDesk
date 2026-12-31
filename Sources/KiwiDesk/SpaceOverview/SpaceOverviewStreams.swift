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
                    size: CGSize(
                        width: (frame.width * scale).rounded(),
                        height: (frame.height * scale).rounded()
                    )
                )
            }
        }
    }
}
