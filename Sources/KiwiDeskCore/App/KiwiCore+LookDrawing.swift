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
        var settings = TilingSettings()
        look.admitted.apply(to: &settings)
        var drawing = LookWallpaper.drawn(look: look.name, [:])
        for (_, number, canvas) in connectedCanvases() {
            let name = await drawn(drawing, for: number, canvas, in: settings)
            guard let name else { continue }
            drawing = drawing.adding(name, forScreen: number)
        }
        return drawing.names.isEmpty ? nil : drawing
    }

    /// Draws the worn look's own background for each connected screen
    /// it holds none for, keeps it on the look and everything wearing
    /// it, and sets it on those screens. A later call replaces a
    /// running one, whose screens it finds still without a picture.
    func drawMissingScreens() {
        lookWallpaperSeams.drawing?.cancel()
        lookWallpaperSeams.drawing = nil
        guard let worn = tiler.settings.lookWallpaper,
            case .drawn = worn
        else { return }
        let missing = connectedCanvases().filter {
            fitting(worn, canvas: $0.canvas, number: $0.number) == nil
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

    /// The screens now connected, against the last report: a screen
    /// that just arrived gets the worn look's own drawing. One macOS
    /// already gave a picture of this look keeps what macOS restores.
    func drawForConnectedScreens() {
        let seams = lookWallpaperSeams
        let now = Set(state.workspaces.allDisplays.map(\.id))
        let before = seams.knownDisplays
        seams.knownDisplays = now
        guard seams.armed, let before, !now.subtracting(before).isEmpty,
            let worn = tiler.settings.lookWallpaper,
            case .drawn(_, let map) = worn
        else { return }
        // A second screen of a shape it holds takes that picture.
        let twins = connectedCanvases().compactMap { screen in
            before.contains(screen.display) || map[screen.number] != nil
                ? nil
                : fitting(worn, canvas: screen.canvas, number: screen.number)
                    .map { (screen.display, screen.number, $0.name) }
        }
        if !twins.isEmpty { keepDrawn(twins, beside: [], on: worn) }
        drawMissingScreens()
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

    /// The connected screens with the number each holds and its size.
    func connectedCanvases() -> [(
        display: DisplayID, number: Int, canvas: ScreenCanvas
    )] {
        let order = liveScreenOrder
        return state.workspaces.allDisplays.compactMap { display in
            guard let number = order.number(of: display.fingerprint),
                let canvas = lookWallpaperSeams.canvas(display.id)
            else { return nil }
            return (display.id, number, canvas)
        }
    }

    /// The library picture of `drawing`'s look for one screen, drawn
    /// where it holds none of that shape and encoded off the main
    /// actor; nil where the app has no drawing of that name.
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
            let image = lookWallpaperSeams.draw(look, settings, canvas)
        else { return nil }
        let library = wallpaperLibrary
        return await Task.detached {
            WallpaperLibrary.encoded(image).flatMap { try? library.add($0) }
        }.value
    }

    /// The colours the drawing `worn` was made in: those of the saved
    /// look holding it, else the live ones where none does.
    private func colours(of worn: LookWallpaper) -> TilingSettings {
        let holder = userLooks.first {
            $0.wallpaper?.sharesDrawing(with: worn) == true
        }
        guard let holder else { return tiler.settings }
        var settings = TilingSettings()
        holder.admitted.apply(to: &settings)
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
        for var look in userLooks {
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
        setWallpapers(drawn + undrawn)
    }
}
