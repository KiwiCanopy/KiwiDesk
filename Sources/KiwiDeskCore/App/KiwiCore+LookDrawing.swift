import CoreGraphics
import Foundation

/// A shipped look's drawn background as a wallpaper (#3925): the GUI
/// draws it (`LookWallpaperSeams.draw`), Core stores one per screen
/// shape, and a look wearing its drawing draws one for a screen it
/// has none for. A picture the user chose is never drawn over.
extension KiwiCore {
    /// The app's drawing of a shipped look, installed at launch; a
    /// Core without one sets the closest picture it holds.
    public var drawLookWallpaper: LookDrawer {
        get { lookWallpaperSeams.draw }
        set { lookWallpaperSeams.draw = newValue }
    }

    /// One screen and the library picture it gets.
    typealias ScreenPicture = (
        display: DisplayID, number: Int, name: String
    )

    /// The drawing of shipped `look` for every connected screen, in
    /// its own colours; nil where it draws none or none was kept.
    func drawing(ofShipped look: ShelfLook) async -> LookWallpaper? {
        let settings = Self.paint(of: look)
        var drawing = LookWallpaper.drawn(look: look.name, [:])
        for (_, number, canvas) in connectedCanvases() {
            let name = await drawn(drawing, for: number, canvas, in: settings)
            guard let name else { continue }
            drawing = drawing.adding(name, forScreen: number)
        }
        return drawing.names.isEmpty ? nil : drawing
    }

    /// Draws the worn look's own background for each connected screen
    /// that has not worn it and that it holds none for, keeps it on the
    /// look and everything wearing it, and sets it on those screens. A
    /// later call replaces a running one, whose screens it finds still
    /// without a picture.
    func drawMissingScreens() {
        lookWallpaperSeams.drawing?.cancel()
        lookWallpaperSeams.drawing = nil
        guard let live = tiler.settings.lookWallpaper,
            case .drawn = live
        else { return }
        let worn = asWorn(live)
        guard !awaitsSync(worn) else { return }
        let missing = connectedCanvases().filter {
            !hasWornDrawing($0.display)
                && fitting(worn, canvas: $0.canvas, number: $0.number)
                    == nil
        }
        guard !missing.isEmpty else { return }
        let settings = colours(of: worn)
        lookWallpaperSeams.drawing = Task { @MainActor [weak self] in
            var drawing = worn
            var drawn: [ScreenPicture] = []
            var undrawn: [ScreenPicture] = []
            for (display, number, canvas) in missing {
                guard let self, !Task.isCancelled else { return }
                if let name = await self.drawn(
                    drawing,
                    for: number,
                    canvas,
                    in: settings
                ) {
                    drawing = drawing.adding(name, forScreen: number)
                    drawn.append((display, number, name))
                } else if let name = worn.name(forScreen: number) {
                    undrawn.append((display, number, name))
                }
            }
            guard let self, !Task.isCancelled else { return }
            self.keepDrawn(drawn, beside: undrawn, on: worn)
        }
    }

    /// Gives each screen that has not worn the live drawing the picture
    /// that fits it, or draws one; one that wore it and comes back
    /// keeps what macOS restores, or a wallpaper changed by hand would
    /// be lost. The first report after a launch only counts screens.
    func drawForConnectedScreens() {
        let seams = lookWallpaperSeams
        let displays = state.workspaces.allDisplays
        guard seams.dressed != nil else {
            seams.dressed = Set(displays.map { wallpaperIdentity($0.id) })
            return
        }
        guard seams.armed,
            let live = tiler.settings.lookWallpaper,
            case .drawn = live
        else { return }
        let joined = displays.filter { !hasWornDrawing($0.id) }
        guard !joined.isEmpty else { return }
        let worn = asWorn(live)
        let held = joined.compactMap { display -> ScreenPicture? in
            guard let number = screenNumber(of: display.id),
                let name = wallpaperName(worn, on: display.id)
            else { return nil }
            return (display.id, number, name)
        }
        if !held.isEmpty { setWallpapers(held) }
        drawMissingScreens()
    }

    /// Whether `display` took the live wallpaper since it was worn.
    private func hasWornDrawing(_ display: DisplayID) -> Bool {
        lookWallpaperSeams.dressed?.contains(wallpaperIdentity(display))
            == true
    }

    /// The UUID macOS restores a screen's wallpaper by: it survives a
    /// new id, name or resolution, and no other monitor shares it.
    func wallpaperIdentity(_ display: DisplayID) -> String {
        desktopMemory.readDisplayUUID(display) ?? "\(display.raw)"
    }

    /// The library picture `worn`, an `asWorn(_:)` wallpaper, puts on
    /// `display`, the one answer for a set, a read-back and a preview:
    /// by screen number, or by shape for a look's own drawing, nil
    /// while none fits.
    func wallpaperName(
        _ worn: LookWallpaper,
        on display: DisplayID
    ) -> String? {
        guard let number = screenNumber(of: display) else { return nil }
        guard case .drawn = worn,
            let canvas = lookWallpaperSeams.canvas(display)
        else { return worn.name(forScreen: number) }
        return fitting(worn, canvas: canvas, number: number)?.name
    }

    /// `wallpaper` as the connected screens wear it. A drawing gains
    /// every picture the saved looks hold of it: a profile picked
    /// before a screen joined lags behind its look. The user's own
    /// pictures are `renumbered(_:)`. Reads files, so a caller asks
    /// once.
    func asWorn(_ wallpaper: LookWallpaper) -> LookWallpaper {
        guard case .drawn = wallpaper else { return renumbered(wallpaper) }
        return userLooks.compactMap(\.wallpaper).reduce(wallpaper) {
            guard case .drawn(_, let map) = $1, $1.sharesDrawing(with: $0)
            else { return $0 }
            return map.sorted { $0.key < $1.key }.reduce($0) {
                $0.names.contains($1.value)
                    ? $0 : $0.adding($1.value, forScreen: $1.key)
            }
        }
    }

    /// Whether a picture of `wallpaper` has not reached this Mac yet
    /// (sync); drawing it anew would store it twice.
    public func awaitsSync(_ wallpaper: LookWallpaper) -> Bool {
        !wallpaper.names.allSatisfy(wallpaperLibrary.has)
    }

    /// The library name `wallpaper` holds for a screen of `canvas`:
    /// its own number's where that fits, else the first that does.
    func fitting(
        _ wallpaper: LookWallpaper,
        canvas: ScreenCanvas,
        number: Int
    ) -> (key: Int, name: String)? {
        guard case .drawn(_, let map) = wallpaper else { return nil }
        let library = wallpaperLibrary
        let order = map.sorted {
            ($0.key == number ? 0 : $0.key) < ($1.key == number ? 0 : $1.key)
        }
        return order.first {
            library.pixelSize(of: $0.value).map(canvas.isCovered) == true
        }.map { ($0.key, $0.value) }
    }

    /// The connected screens with the number each holds and its size,
    /// by number.
    func connectedCanvases() -> [(
        display: DisplayID, number: Int, canvas: ScreenCanvas
    )] {
        let order = liveScreenOrder
        return state.workspaces.allDisplays.compactMap { display in
            guard let number = order.number(of: display.fingerprint),
                let canvas = lookWallpaperSeams.canvas(display.id)
            else { return nil }
            return (display.id, number, canvas)
        }.sorted { $0.1 < $1.1 }
    }

    /// The library picture of `drawing`'s look for one screen, drawn
    /// where it holds none of that shape and encoded off the main
    /// actor; nil where the app has no drawing of that name or the
    /// task was cancelled.
    private func drawn(
        _ drawing: LookWallpaper,
        for number: Int,
        _ canvas: ScreenCanvas,
        in settings: TilingSettings
    ) async -> String? {
        if let held = fitting(drawing, canvas: canvas, number: number) {
            return held.name
        }
        guard case .drawn(let look, _) = drawing,
            let image = await lookWallpaperSeams.draw(
                look,
                settings,
                canvas
            )
        else { return nil }
        let library = wallpaperLibrary
        return await Task.detached {
            WallpaperLibrary.encoded(image).flatMap { try? library.add($0) }
        }.value
    }

    /// The colours the drawing `worn` was made in: its shipped look's,
    /// so an own look holding it draws no new screen in its own paint
    /// (#4048); else those of the saved look holding it, else the live
    /// ones.
    private func colours(of worn: LookWallpaper) -> TilingSettings {
        if case .drawn(let name, _) = worn,
            let shipped = bundledLooks.first(where: { $0.name == name })
        {
            return Self.paint(of: shipped)
        }
        let holder = userLooks.first {
            $0.wallpaper?.sharesDrawing(with: worn) == true
        }
        guard let holder else { return tiler.settings }
        return Self.paint(of: holder)
    }

    /// Default settings wearing `look`'s paint.
    private static func paint(
        of look: ShelfLook
    ) -> TilingSettings {
        var settings = TilingSettings()
        look.admitted.apply(to: &settings)
        return settings
    }

    /// Adds `drawn` to the worn drawing wherever it is stored — the
    /// saved look, the live settings, the live profile — then sets
    /// each picture on its own screen alone, so a wallpaper changed
    /// by hand on another screen stays. `undrawn` screens wear the
    /// closest picture, stored nowhere. A wear of something else since
    /// `worn` drops them all.
    private func keepDrawn(
        _ drawn: [ScreenPicture],
        beside undrawn: [ScreenPicture],
        on worn: LookWallpaper
    ) {
        let names = Set(drawn.map(\.name))
        guard let live = tiler.settings.lookWallpaper,
            live.sharesDrawing(with: worn)
        else { return trashUnnamedWallpapers(names) }
        guard !drawn.isEmpty else { return _ = setWallpapers(undrawn) }
        let adding: (LookWallpaper?) -> LookWallpaper? = { held in
            guard let held, held.sharesDrawing(with: worn) else {
                return held
            }
            return drawn.reduce(held) {
                $0.adding($1.name, forScreen: $1.number)
            }
        }
        // The raw looks, so a newer build's keys survive the rewrite.
        for var look in (try? lookLibrary.libraryLooks()) ?? [] {
            let held = look.wallpaper
            look.wallpaper = adding(held)
            guard look.wallpaper != held else { continue }
            do {
                try lookLibrary.save(look)
            } catch {
                onLog("wallpaper: \(look.name) not extended: \(error)")
            }
        }
        onLookLibraryChanged()
        lookWallpaperSeams.extending = true
        tiler.settings.lookWallpaper = adding(live)
        writeThroughLiveProfile(
            .settings { $0.lookWallpaper = adding($0.lookWallpaper) }
        )
        lookWallpaperSeams.extending = false
        // A screen that changed shape while its picture was drawn
        // would keep it cropped, as worn: it gets a new one instead.
        let reshaped = drawn.filter {
            guard let canvas = lookWallpaperSeams.canvas($0.display),
                let size = wallpaperLibrary.pixelSize(of: $0.name)
            else { return false }
            return !canvas.isCovered(by: size)
        }.map(\.display)
        setWallpapers(
            (drawn + undrawn).filter { !reshaped.contains($0.display) }
        )
        if !reshaped.isEmpty { drawMissingScreens() }
    }
}
