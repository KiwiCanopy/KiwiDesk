import KiwiDeskCore
import SwiftUI

/// The tiles' wallpaper badge and drop cue (#3478): the badge opens
/// the wallpaper items of the tile's own menu, built by the one
/// `menuItem`, so its labels cannot drift from the row menu's (#845).
extension LooksShelf {
    func wallpaperBadge(_ look: ShelfLook) -> some View {
        // The raw value, as Remove's grey reads it: a name this build
        // cannot use still holds a picture Remove can clear.
        LookWallpaperBadge(wallpaper: look.wallpaper) {
            ForEach(Self.wallpaperMenu, id: \.id) { key in
                menuItem(key, look, divides: false)
            }
        }
    }

    /// A shipped tile's badge (#3925): its whole menu is wallpaper
    /// items, each saving a copy.
    func copyBadge(_ look: ShelfLook) -> some View {
        LookWallpaperBadge(wallpaper: nil, onCopy: true) {
            bundledMenu(look)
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

    /// Teaches the drop while no saved look holds a picture; with
    /// none saved too, since a shipped look takes one (#3925).
    @ViewBuilder var wallpaperHint: some View {
        if !model.userLooks.contains(where: { $0.wallpaper != nil }) {
            Text(
                L(
                    "looks.wallpaper.hint",
                    "Drop a picture on a look to give it a wallpaper."
                )
            )
            .font(.caption)
            .foregroundStyle(SettingsTheme.ink3)
        }
    }
}
