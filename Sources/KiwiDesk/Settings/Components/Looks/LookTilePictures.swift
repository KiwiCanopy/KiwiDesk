import Combine
import CoreGraphics
import Foundation
import KiwiDeskCore

/// Look tiles' pictures (#3478): each decoded once at tile size off
/// the main actor and kept by library name, which is the picture's
/// hash, so a redraw never decodes and a changed picture is a new
/// name. A name that did not decode is remembered too, so a picture
/// not yet synced is not read again on every redraw.
@MainActor
final class LookTilePictures: ObservableObject {
    static let shared = LookTilePictures()

    /// The long side a tile's picture is decoded to, in pixels.
    static let maxPixels = 480
    /// A tile's shape, near enough to a screen's that both read one
    /// picture alike.
    nonisolated static let aspect: CGFloat = 1.6

    @Published private var decoded: [String: LookPicture] = [:]
    private var asked: Set<String> = []

    /// The picture named `name`, nil until its decode lands; the
    /// first ask starts it.
    func picture(
        named name: String,
        in library: WallpaperLibrary
    ) -> LookPicture? {
        if let picture = decoded[name] { return picture }
        // A picture not here yet (sync) is asked again on a later draw.
        guard library.has(name), asked.insert(name).inserted else {
            return nil
        }
        let url = library.url(of: name)
        let pixels = Self.maxPixels
        Task.detached(priority: .utility) { [weak self] in
            guard
                let image = WallpaperShrink.thumbnail(
                    at: url,
                    maxPixels: pixels
                )
            else { return }
            let picture = LookPicture(image, filling: Self.aspect)
            await MainActor.run { self?.decoded[name] = picture }
        }
        return nil
    }
}
