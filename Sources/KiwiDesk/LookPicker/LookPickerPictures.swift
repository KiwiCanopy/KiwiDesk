import Combine
import CoreGraphics
import Foundation
import ImageIO
import KiwiDeskCore

/// The look picker's decoded pictures (#3478, #3038 ▸ Ruling
/// 2026-11-26): each card's picture decoded once, downsampled to the
/// screen's pixel size, keyed by the card's id and never by a view's
/// state, so a fast step draws a ready image rather than decoding a
/// full-size one per frame. Decoding starts as the picker opens.
@MainActor
final class LookPickerPictures: ObservableObject {
    private let library: WallpaperLibrary?
    private let maxPixels: Int
    /// The picture a look puts on the picker's screen, Core's answer,
    /// which reads files: asked once per wallpaper (`names`).
    private let pick: (LookWallpaper) -> String?
    private var names: [(wallpaper: LookWallpaper, name: String?)] = []
    /// Where the caption stands; nil shades no picture.
    private let seat: LookCaptionSeat?
    @Published private(set) var decoded: [String: LookPicture] = [:]

    init(
        library: WallpaperLibrary?,
        maxPixels: Int,
        seat: LookCaptionSeat? = nil,
        pick: @escaping (LookWallpaper) -> String?
    ) {
        self.seat = seat
        self.library = library
        self.maxPixels = maxPixels
        self.pick = pick
    }

    /// A picker with no pictures, for a test and a host without one.
    static var none: LookPickerPictures {
        LookPickerPictures(library: nil, maxPixels: 0) { _ in nil }
    }

    /// The library name `entry` sets on the picker's screen.
    func name(
        of entry: LookPickerEntry?,
        over settings: TilingSettings
    ) -> String? {
        guard let wallpaper = entry?.wallpaper(over: settings)
        else { return nil }
        if let known = names.first(where: { $0.wallpaper == wallpaper }) {
            return known.name
        }
        let name = pick(wallpaper)
        names.append((wallpaper, name))
        return name
    }

    /// Whether `entry` shows a picture: its file is in the library,
    /// decoded yet or not.
    func shows(
        _ entry: LookPickerEntry,
        over settings: TilingSettings
    ) -> Bool {
        name(of: entry, over: settings)
            .map { library?.has($0) == true } ?? false
    }

    /// The decoded picture `entry` draws, nil until it is ready or
    /// where the card has none.
    func picture(
        of entry: LookPickerEntry?,
        over settings: TilingSettings
    ) -> LookPicture? {
        name(of: entry, over: settings).flatMap { decoded[$0] }
    }

    /// Decodes every card's picture off the main actor, once each.
    func prepare(_ cards: [LookPickerEntry], over settings: TilingSettings) {
        guard let library else { return }
        let names = Set(cards.compactMap { name(of: $0, over: settings) })
            .filter { decoded[$0] == nil }
        // A shipped look's drawing knows its ink, worn or not (#3976).
        var light: [String: Bool] = [:]
        for card in cards {
            guard case .drawn(let look, _)? = card.wallpaper(over: settings),
                let name = name(of: card, over: settings)
            else { continue }
            light[name] = LookPattern(rawValue: look)?.isLight
        }
        let pixels = maxPixels
        let seat = seat
        for name in names {
            let url = library.url(of: name)
            let onLight = light[name]
            Task.detached(priority: .userInitiated) { [weak self] in
                guard
                    let image = WallpaperShrink.thumbnail(
                        at: url,
                        maxPixels: pixels
                    )
                else { return }
                let picture =
                    seat.map {
                        LookPicture(image, behind: $0, onLight: onLight)
                    }
                    ?? LookPicture(image, filling: LookTilePictures.aspect)
                await MainActor.run { self?.decoded[name] = picture }
            }
        }
    }
}
