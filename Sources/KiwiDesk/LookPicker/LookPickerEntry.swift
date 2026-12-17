import KiwiDeskCore

/// One card of the look picker (#3038): a look of the library, or
/// the worn look no library look matches, drawn first as "Current"
/// (owner ruling Q5).
struct LookPickerEntry: Identifiable, Equatable {
    enum Kind: Equatable {
        /// The worn look, not saved.
        case current
        case bundled
        case saved
    }

    var look: ShelfLook
    var kind: Kind
    /// Whether wearing it sets a wallpaper (#3966).
    var setsWallpaper = false
    /// What ⌥↩ does on a shipped look's card (#3977).
    var ownWallpaper: OwnWallpaperCopy?

    var id: String {
        switch kind {
        case .current: "current"
        case .bundled: "bundled:\(look.name)"
        case .saved: "saved:\(look.name)"
        }
    }

    /// The cards in picker order (#3966): Current first where it
    /// exists, then the saved looks, newest first, then the bundled
    /// ones. `saved` is in stored order; `awaitsSync` says
    /// whether a wallpaper's pictures have yet to reach this Mac. A copy
    /// in `copies.covered` has no card but its shipped look's (#3977).
    static func cards(
        current: ShelfLook?,
        bundled: [ShelfLook],
        saved: [ShelfLook],
        copies: OwnWallpaperCopies = OwnWallpaperCopies(),
        awaitsSync: (LookWallpaper) -> Bool
    ) -> [LookPickerEntry] {
        let head = current.map { [LookPickerEntry(look: $0, kind: .current)] }
        return (head ?? [])
            + saved.filter { copies.covered[$0.name] == nil }.newestFirst.map {
                let wallpaper = $0.admitted.wallpaper
                return LookPickerEntry(
                    look: $0,
                    kind: .saved,
                    setsWallpaper: wallpaper.map { !awaitsSync($0) } ?? false
                )
            }
            + bundled.map {
                LookPickerEntry(
                    look: $0,
                    kind: .bundled,
                    ownWallpaper: copies[$0]
                )
            }
    }

    /// A bundled look's drawn ground; the rest take the light.
    var pattern: LookPattern? {
        kind == .bundled ? LookPattern(bundled: look) : nil
    }

    /// The wallpaper this card carries. The Current card's look has
    /// none of its own: the settings hold the worn one.
    func wallpaper(over settings: TilingSettings) -> LookWallpaper? {
        kind == .current
            ? settings.lookWallpaper : look.admitted.wallpaper
    }

    /// Whether the backdrop is light — `picture`, this card's
    /// wallpaper, else its pattern — so what stands over it takes dark
    /// ink and its card a light ground (#3925). The caption has its
    /// own answer, `LookCaptionShade`.
    func standsOnLight(
        _ picture: LookPicture?,
        over settings: TilingSettings
    ) -> Bool {
        picture?.isLight ?? (pattern?.isLight == true)
    }

    /// `settings` with this card's look on: what ↩ gives. The
    /// Current card is the settings themselves.
    func painted(over settings: TilingSettings) -> TilingSettings {
        kind == .current ? settings : look.painted(over: settings)
    }
}
