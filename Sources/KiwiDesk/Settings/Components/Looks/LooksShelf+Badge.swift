import KiwiDeskCore
import SwiftUI

/// The tiles' wallpaper badge and drop cue (#3478): the badge opens
/// the wallpaper items of the tile's own menu, built by the one
/// `menuItem`, so its labels cannot drift from the row menu's (#845).
extension LooksShelf {
    /// Nil for a look with no picture, whose menu and drop still
    /// add one (#4152 ▸ Ruling 13).
    func wallpaperBadge(_ look: ShelfLook) -> AnyView? {
        // The raw value, as Remove's grey reads it: a name this build
        // cannot use still holds a picture Remove can clear.
        look.wallpaper.map { wallpaper in
            AnyView(
                LookWallpaperBadge(wallpaper: wallpaper) {
                    ForEach(Self.wallpaperMenu, id: \.id) { key in
                        menuItem(key, look, divides: false)
                    }
                }
            )
        }
    }

    /// The saved tiles' wallpaper items, in their row menu's order.
    static var wallpaperMenu: [SettingKey] {
        ColorsRowOrder.looksContextMenu.filter {
            switch $0 {
            case .colours(.lookChooseWallpaper),
                .colours(.lookUseCurrentWallpaper),
                .colours(.lookRemoveWallpaper):
                true
            default: false
            }
        }
    }

    /// Keeps the tile under a dragged picture marked; a tile the
    /// drag leaves clears only its own mark.
    func dropTargeted(_ over: Bool, _ look: ShelfLook) {
        if over {
            dropTarget = look.name
        } else if dropTarget == look.name {
            dropTarget = nil
        }
    }

    /// Teaches the drop and the menu, which a tile with no picture
    /// shows nothing of; a shipped look takes one too (#3925).
    var wallpaperHint: some View {
        Text(
            L(
                "looks.wallpaper.hint",
                "Drop a picture on a look to give it a wallpaper, or "
                    + "right-click it for more."
            )
        )
        .font(.caption)
        .foregroundStyle(SettingsTheme.ink3)
        .fixedSize(horizontal: false, vertical: true)
    }
}
