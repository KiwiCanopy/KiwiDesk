import AppKit

/// The window macOS shows a screen's wallpaper in (#4528). A picture
/// of it needs no file and so raises no folder prompt, and shows a
/// moving wallpaper as it stands.
enum WallpaperWindow {
    /// The highest on-screen window at or below the desktop's level
    /// that fills `screen` exactly. Owner and title are localised, so
    /// neither is read.
    static func match(
        in list: [[String: Any]],
        filling screen: CGRect,
        below level: Int = Int(CGWindowLevelForKey(.desktopWindow))
    ) -> WindowID? {
        var best: (layer: Int, id: CGWindowID)?
        for info in list {
            guard let layer = info[kCGWindowLayer as String] as? Int,
                layer <= level, layer > best?.layer ?? .min,
                let id = info[kCGWindowNumber as String] as? CGWindowID,
                let bounds = info[kCGWindowBounds as String]
                    as? NSDictionary,
                CGRect(dictionaryRepresentation: bounds as CFDictionary)
                    == screen
            else { continue }
            best = (layer, id)
        }
        return best.map { WindowID($0.id) }
    }
}

extension KiwiCore {
    /// The window showing `display`'s wallpaper now, nil where macOS
    /// lists none. Ask again after a Desktop switch: each has its own.
    public func wallpaperWindow(on display: DisplayID) -> WindowID? {
        WallpaperWindow.match(
            in: WindowListRead.copy("wallpaper", [.optionOnScreenOnly])
                ?? [],
            filling: CGDisplayBounds(CGDirectDisplayID(display.raw))
        )
    }
}
