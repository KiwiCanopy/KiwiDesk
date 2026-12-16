import AppKit

/// The look picker's Core doors (#3038): which look is worn, the
/// wear on ↵ and the ⌘S quick-save. The GUI reads and writes
/// through these alone, never `match` or the store beside them.
extension ShelfLook {
    /// The Lua the look picker's shortcut runs (#3038): the one
    /// spelling the seed and the Settings row share.
    public static let pickerLua = "look.show_picker()"

    /// Whether this look's picture is the one `settings` carry, or a
    /// drawing of it for other screens; true where neither has one.
    func holdsPicture(of settings: TilingSettings) -> Bool {
        wallpaper == settings.lookWallpaper
            || wallpaper?.sharesDrawing(with: settings.lookWallpaper) == true
    }
}

extension KiwiCore {
    /// The screen the picker covers: the one showing the focused
    /// Space, else none, and the GUI takes the pointer's.
    public func lookPickerScreen() -> NSScreen? {
        focusedScreen.flatMap(screen(for:))
    }

    /// The bundled or saved look the live settings wear whole,
    /// colours included; nil when none does or the library cannot be
    /// read.
    public var wornLibraryLook: ShelfLook? {
        guard let worn = wornLibraryMatch, worn.match == .applied
        else { return nil }
        return worn.look
    }

    /// The library look worn and how far (#3924): one worn whole
    /// before one in other colours. Several may match alike, so the
    /// one holding the worn picture wins, else the first as
    /// `look.list` orders. Nil for no match or an unreadable library.
    var wornLibraryMatch: (look: ShelfLook, match: LookMatch)? {
        libraryMatch(of: tiler.settings)
    }

    /// `wornLibraryMatch` over any settings, so an open draft reads
    /// the same verdict (#3925).
    func libraryMatch(
        of settings: TilingSettings
    ) -> (look: ShelfLook, match: LookMatch)? {
        guard let saved = try? lookLibrary.libraryLooks() else {
            return nil
        }
        let looks = (bundledLooks + saved.map(\.admitted)).map {
            (look: $0, match: $0.match(settings))
        }
        for match in [LookMatch.applied, .otherColors] {
            let worn = looks.filter { $0.match == match }
            let pictured = worn.first {
                $0.look.holdsPicture(of: settings)
            }
            if let found = pictured ?? worn.first { return found }
        }
        return nil
    }

    /// Whether `settings` wear `look` whole and no other library look
    /// holds the picture they carry: a copy shares its shipped look's
    /// paint, so paint alone cannot tell the two apart (#3925).
    public func wears(_ look: ShelfLook, in settings: TilingSettings) -> Bool {
        let look = look.admitted
        guard look.match(settings) == .applied else { return false }
        if look.holdsPicture(of: settings) { return true }
        let saved = (try? lookLibrary.libraryLooks()) ?? []
        return !(bundledLooks + saved.map(\.admitted)).contains {
            $0.holdsPicture(of: settings) && $0.match(settings) == .applied
        }
    }

    /// The worn look when no library look matches it — the picker's
    /// "Current" card, which the GUI names; nil while the library
    /// cannot be read, so a saved look never shows as unsaved.
    public func unsavedWornLook() -> ShelfLook? {
        guard (try? lookLibrary.libraryLooks()) != nil,
            wornLibraryLook == nil
        else { return nil }
        return ShelfLook.current(named: "", in: tiler.settings)
    }

    /// Wears `look` for good: picked live, windows placed at once
    /// with no animation, and written into the live profile's file
    /// (with no profile live it lasts the session). `ready` runs at
    /// most once, after the frames are issued — a held pass
    /// (`MotionGate`) may still place them later. A look with a
    /// picture sets it through the pick's `lookWallpaper` write, and
    /// `ready` waits for macOS to report it on every screen (#3478);
    /// the caller caps that wait.
    public func wearPickedLook(
        _ look: ShelfLook,
        ready: @escaping @MainActor () -> Void
    ) {
        let before = tiler.settings.lookWallpaper
        let pick: SettingsEdit = { look.pick(into: &$0) }
        writeTourEditThrough(live: pick, stored: pick, animated: false)
        reassertWallpaper(ifUnchangedFrom: before)
        awaitWallpaperShown(ready: ready)
    }

    /// Saves the worn look under `base`, or the first free
    /// `base N`, and tells the library's readers.
    @discardableResult
    public func saveWornLook(base: String) throws -> ShelfLook {
        let look = try saveLook(
            named: freeLookName(base: base),
            from: tiler.settings
        )
        onLookLibraryChanged()
        return look
    }

    /// Renames a saved look from the picker and tells the library's
    /// readers, answering the name it stored; throws as
    /// `renameLook` refuses.
    @discardableResult
    public func renamePickedLook(
        from old: String,
        to new: String
    ) throws -> String {
        let stored = try renameLook(from: old, to: new)
        onLookLibraryChanged()
        return stored
    }
}
