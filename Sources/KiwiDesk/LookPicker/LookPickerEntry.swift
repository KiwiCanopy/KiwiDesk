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
    /// Whether ⌥↩ is offered on this card, and whether the look's own
    /// wallpaper is on already (#3977).
    var ownWallpaper: LookOwnWallpaper?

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
    /// whether a wallpaper's pictures have yet to reach this Mac;
    /// `ownIsOn` whether a shipped look is worn and the screens show
    /// its own wallpaper.
    static func cards(
        current: ShelfLook?,
        bundled: [ShelfLook],
        saved: [ShelfLook],
        ownIsOn: (ShelfLook) -> Bool,
        awaitsSync: (LookWallpaper) -> Bool
    ) -> [LookPickerEntry] {
        let head = current.map { [LookPickerEntry(look: $0, kind: .current)] }
        return (head ?? [])
            + saved.newestFirst.map {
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
                    ownWallpaper: ownIsOn($0) ? .on : .replaces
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

/// What the "Wear with Wallpaper" line under a shipped look says
/// (#3977 ▸ Ruling 2026-12-18).
enum LookOwnWallpaper: Equatable {
    /// Pressing it replaces the wallpaper.
    case replaces
    /// That look and its own picture are on; a press draws it again.
    case on
}
