import AppKit
import KiwiDeskCore

/// The first draw, the clock and the pictures.
extension SpaceOverviewController {
    // MARK: pictures

    /// The windows on the screens now, as large as they stand there, so
    /// the overview can start as a picture of the desk.
    func askFirstPictures() {
        guard let opening, let pictures = opening.pictures else { return }
        pictures.onPicture = { [weak self] in
            self?.take($1, of: $0)
        }
        pictures.onEnded = { [weak self] in self?.ended($0) }
        findWallpapers()
        var wants = wallpaperWants()
        for column in opening.model.columns
        where column.spaces.indices.contains(column.zoomed) {
            let pixels = pixels(on: column.display)
            wants += onScreen(column).map {
                WindowPictures.Want(
                    window: $0.id,
                    size: SpaceOverviewStreams.pictureSize(
                        of: $0.size,
                        filling: $0.frame.size,
                        scale: pixels
                    ),
                    live: false
                )
            }
        }
        pictures.want(wants)
    }

    /// The windows of the Space a screen shows that stand on it now.
    private func onScreen(
        _ column: SpaceOverviewColumn
    ) -> [(id: WindowID, frame: CGRect, size: CGSize)] {
        let space = column.spaces[column.zoomed]
        let area = CGRect(origin: .zero, size: space.bounds.size)
        return space.windows.reversed().compactMap { window in
            guard case .shown(let frame) = window.place,
                frame.intersects(area)
            else { return nil }
            return (window.id, frame, window.size)
        }
    }

    /// Pixels a point, for every picture on `display`.
    func pixels(on display: DisplayID) -> CGFloat {
        core.screen(for: display)?.backingScaleFactor ?? 2
    }

    /// Asked again after a Desktop switch: each has its own wallpaper.
    func findWallpapers() {
        guard var opening else { return }
        guard opening.art.mode == .pictures else { return readWallpapers() }
        opening.wallpapers = [:]
        for column in opening.model.columns {
            if let id = core.wallpaperWindow(on: column.display) {
                opening.wallpapers[id] = column.display
            }
        }
        self.opening = opening
    }

    private func wallpaperWants() -> [WindowPictures.Want] {
        guard let opening else { return [] }
        return opening.wallpapers.compactMap { id, display in
            opening.model.column(of: display).map { column in
                let pixels = pixels(on: column.display)
                return WindowPictures.Want(
                    window: id,
                    size: CGSize(
                        width: column.frame.width * pixels,
                        height: column.frame.height * pixels
                    ),
                    live: false
                )
            }
        }
    }

    private func take(_ picture: WindowPicture, of id: WindowID) {
        guard let opening else { return }
        if let display = opening.wallpapers[id] {
            opening.art.take(
                wallpaper: picture,
                on: display,
                width: opening.model.column(of: display)?.frame.width ?? 0
            )
            if opening.isDrawn { return redraw() }
        } else {
            opening.art.take(picture, of: id)
            // That window alone: pictures come over 100 times a second.
            if opening.isDrawn {
                return opening.views.forEach { $0.show(picture, of: id) }
            }
        }
        let complete = opening.model.columns.allSatisfy(isComplete)
        if complete { draw() }
    }

    /// Whether `column` can start as a picture of its screen.
    private func isComplete(_ column: SpaceOverviewColumn) -> Bool {
        guard let art = opening?.art, art.wallpapers[column.display] != nil,
            column.spaces.indices.contains(column.zoomed)
        else { return false }
        return onScreen(column).allSatisfy { art.pictures[$0.id] != nil }
    }

    /// The Spaces in view stream, the selection's screen first.
    func askPictures() {
        guard var opening, opening.isDrawn, let pictures = opening.pictures
        else { return }
        let here = opening.model.selection?.display
        let columns = opening.model.columns.sorted {
            $0.display == here && $1.display != here
        }
        var wants = wallpaperWants().sorted {
            $0.window.raw < $1.window.raw
        }
        for column in columns {
            wants += SpaceOverviewStreams.wants(
                spaces: column.spaces,
                geometry: column.geometry,
                offset: column.offset.target,
                pixelsPerPoint: pixels(on: column.display)
            )
        }
        let known = Set(wants.map(\.window))
        let held = (opening.model.lift?.inHand ?? [])
            .filter { !known.contains($0.id) }
        wants += SpaceOverviewStreams.held(
            held,
            pixelsPerPoint: columns.map { pixels(on: $0.display) }.max() ?? 2
        )
        guard wants != opening.wants else { return }
        opening.wants = wants
        self.opening = opening
        pictures.want(wants)
    }

    /// Stopped from macOS, or refused: it closes, and an opening after
    /// a refusal shows panels. One nobody has seen yet starts over so
    /// at once, or the shortcut would seem dead.
    private func ended(_ why: WindowPictures.End) {
        let isSeen = opening?.isDrawn ?? true
        if why == .denied { core.noteWindowPicturesDenied() }
        close()
        guard why == .denied, !isSeen else { return }
        after(0) { [weak self] in self?.show() }
    }

    // MARK: the first draw

    /// Shows every screen in one go: from a picture of the desk where
    /// that is complete, else faded in as it will stand.
    func draw() {
        guard var opening, !opening.isDrawn else { return }
        opening.isDrawn = true
        opening.model.readShownShelves()
        self.opening = opening
        let model = opening.model
        var zooms = false
        for (column, view) in zip(model.columns, opening.views) {
            let camera =
                opening.art.mode == .pictures && !model.still
                && isComplete(column)
            if camera {
                zooms = true
                column.zoom.jump(to: 1)
                column.zoom.target = 0
            }
            fade(view, to: 1, over: model.still ? 0 : camera ? 0.08 : 0.15)
        }
        if zooms {
            model.ground.jump(to: 0)
            model.ground.go(to: 1, over: 0.25)
            model.chrome.jump(to: 0)
            model.chrome.go(to: 1, over: 0.12, after: 0.18)
        }
        askPictures()
        changed()
    }

    func fade(_ view: NSView, to alpha: CGFloat, over seconds: TimeInterval) {
        guard seconds > 0 else {
            view.alphaValue = alpha
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = seconds
            view.animator().alphaValue = alpha
        }
    }

    // MARK: the clock

    /// Something changed: draw now, and go on while anything moves.
    func changed() {
        guard let opening, opening.isDrawn else { return }
        opening.field.show(opening.model)
        askPictures()
        redraw()
        run()
    }

    func redraw() {
        guard let opening, opening.isDrawn else { return }
        for view in opening.views { view.draw() }
    }

    private func run() {
        if clock == nil, let screen = clockScreen {
            clock = DisplayLinkDriver(screen: screen) { [weak self] dt in
                self?.tick(dt)
            }
        }
        clock?.start()
    }

    private var clockScreen: NSScreen? {
        opening?.model.selection.flatMap { core.screen(for: $0.display) }
            ?? NSScreen.main
    }

    /// A close's camera runs on the same clock (`grow`).
    func tick(_ dt: TimeInterval) {
        guard let opening else {
            clock?.stop()
            return
        }
        let moves = opening.model.step(min(dt, 0.05))
        let owes = opening.model.readShelf()
        askPictures()
        redraw()
        if !moves, !owes { clock?.stop() }
    }
}

extension SpaceOverviewController {
    /// Draws the bars of the Spaces in view one a turn while the first
    /// pictures are awaited, so the first frames draw few.
    func prepareShelves() {
        guard let opening, !opening.isDrawn else { return }
        let owes = opening.model.readShelf()
        guard owes else { return }
        let current = number
        after(0) { [weak self] in
            guard self?.number == current else { return }
            self?.prepareShelves()
        }
    }
}
