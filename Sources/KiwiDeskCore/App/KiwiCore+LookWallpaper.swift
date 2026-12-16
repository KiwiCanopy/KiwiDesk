import AppKit
import Foundation

/// What a set of a look's picture did on one screen (#3478), for the
/// log and the suites.
enum WallpaperSetOutcome: Equatable, Sendable {
    /// macOS took the set.
    case set
    /// The screen already shows this picture, so nothing was sent.
    case alreadyShown
    /// The screen shows a full-screen app's Space, where a set
    /// lands on a throwaway entry (the L4 spike).
    case fullScreenSpace
    /// The picture has not reached this Mac's library yet (sync).
    case notInLibrary
    /// The look's own background is drawn for this screen first
    /// (#3925); the picture follows.
    case drawing
    /// macOS refused the set.
    case refused
}

/// Setting the worn look's picture (#3478): the one trigger is a
/// change of `TilingSettings.lookWallpaper`, whatever install wrote
/// it — a pick, a profile or Desktop switch, the shared look, the
/// picker — through `tiler.onLookWallpaper`. A look without a
/// picture clears the field and touches nothing.
extension KiwiCore {
    /// The pictures looks carry, in the config folder.
    public var wallpaperLibrary: WallpaperLibrary {
        WallpaperLibrary(configDirectory: configDirectory)
    }

    /// The copies macOS wears, in this Mac's folder.
    var wallpaperCopies: WallpaperMachineCopies {
        WallpaperMachineCopies(machineDirectory: machineDirectory)
    }

    /// Bootstrap-time: the one wiring of the trigger.
    func wireLookWallpaper() {
        tiler.onLookWallpaper = { [weak self] wallpaper in
            guard let self, self.lookWallpaperSeams.armed,
                !self.lookWallpaperSeams.extending, let wallpaper
            else { return }
            self.setWallpaper(wallpaper)
        }
    }

    /// Sets `wallpaper` on each connected screen's current Desktop:
    /// screen k wears its own entry, else the lowest-numbered one,
    /// numbered by `liveScreenOrder` (#3647). A look's own drawing
    /// goes by the screen's shape instead, and a screen it has none
    /// for is drawn one (#3925). Answers per screen number.
    @discardableResult
    func setWallpaper(
        _ wallpaper: LookWallpaper
    ) -> [Int: WallpaperSetOutcome] {
        let order = liveScreenOrder
        var wanted: [ScreenPicture] = []
        var outcomes: [Int: WallpaperSetOutcome] = [:]
        for display in state.workspaces.allDisplays {
            guard
                let number = order.number(of: display.fingerprint),
                let fallback = wallpaper.name(forScreen: number)
            else { continue }
            if case .drawn = wallpaper,
                let canvas = lookWallpaperSeams.canvas(display.id)
            {
                guard
                    let own = fitting(
                        wallpaper,
                        canvas: canvas,
                        number: number
                    )
                else {
                    outcomes[number] = .drawing
                    continue
                }
                wanted.append((display.id, number, own.name))
            } else {
                wanted.append((display.id, number, fallback))
            }
        }
        outcomes.merge(setWallpapers(wanted)) { _, new in new }
        drawMissingScreens()
        return outcomes
    }

    /// Sets each named library picture on its display, keeping this
    /// Mac's copies of it and of every picture still on a screen.
    @discardableResult
    func setWallpapers(
        _ wanted: [ScreenPicture]
    ) -> [Int: WallpaperSetOutcome] {
        let library = wallpaperLibrary
        let desk = lookWallpaperSeams.desk
        // Keep what a screen still shows and every copy the library
        // still holds, so a Desktop not shown now keeps the file under
        // it; a stat per copy, never a read of the look homes.
        let shown = Set(
            state.workspaces.allDisplays.compactMap {
                desk.current($0.id).flatMap(wallpaperCopies.libraryName)
            }
        )
        let names = Set(wanted.map(\.name).filter(library.has))
        let here = wallpaperCopies.keep(
            names.union(shown),
            from: library
        )
        var outcomes: [Int: WallpaperSetOutcome] = [:]
        for (display, number, name) in wanted {
            outcomes[number] = setWallpaper(
                name,
                on: display,
                available: here.contains(name)
            )
        }
        onLog("wallpaper: set \(outcomes.sorted { $0.key < $1.key })")
        return outcomes
    }

    private func setWallpaper(
        _ name: String,
        on display: DisplayID,
        available: Bool
    ) -> WallpaperSetOutcome {
        let desk = lookWallpaperSeams.desk
        guard available else { return .notInLibrary }
        guard screenShowsUserSpace(on: display) else {
            return .fullScreenSpace
        }
        if let url = desk.current(display),
            wallpaperCopies.libraryName(of: url) == name
        {
            return .alreadyShown
        }
        return desk.set(wallpaperCopies.url(of: name), display)
            ? .set : .refused
    }

    /// An explicit wear of a look whose picture the settings already
    /// carried — a re-pick after a change in System Settings — sets
    /// it again, since the trigger fires on a change alone.
    func reassertWallpaper(ifUnchangedFrom before: LookWallpaper?) {
        guard lookWallpaperSeams.armed,
            let wallpaper = tiler.settings.lookWallpaper,
            wallpaper == before
        else { return }
        setWallpaper(wallpaper)
    }

    /// Calls `ready` once every screen that should wear the live
    /// look's picture reports it, polling the URL read-back (235–480
    /// ms in the L4 spike); at once where there is none to wait for.
    /// The caller caps the wait.
    func awaitWallpaperShown(ready: @escaping @MainActor () -> Void) {
        guard lookWallpaperSeams.armed,
            let wallpaper = tiler.settings.lookWallpaper,
            wallpaperShown(wallpaper) == false
        else { return ready() }
        pollWallpaper(wallpaper, left: 12, ready: ready)
    }

    private func pollWallpaper(
        _ wallpaper: LookWallpaper,
        left: Int,
        ready: @escaping @MainActor () -> Void
    ) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
            MainActor.assumeIsolated { [weak self] in
                guard let self else { return }
                guard left > 0, self.wallpaperShown(wallpaper) == false
                else { return ready() }
                self.pollWallpaper(wallpaper, left: left - 1, ready: ready)
            }
        }
    }

    /// Whether every user-Desktop screen shows its picture of
    /// `wallpaper`, read from the URLs alone.
    func wallpaperShown(_ wallpaper: LookWallpaper) -> Bool {
        let order = liveScreenOrder
        let desk = lookWallpaperSeams.desk
        return state.workspaces.allDisplays.allSatisfy { display in
            guard screenShowsUserSpace(on: display.id),
                let number = order.number(of: display.fingerprint),
                let name = shownName(wallpaper, number, on: display.id),
                wallpaperLibrary.has(name)
            else { return true }
            return desk.current(display.id)
                .flatMap(wallpaperCopies.libraryName) == name
        }
    }

    /// The picture screen `number` should show; nil while its own
    /// drawing is still to be made, which nothing waits for.
    private func shownName(
        _ wallpaper: LookWallpaper,
        _ number: Int,
        on display: DisplayID
    ) -> String? {
        guard case .drawn = wallpaper,
            let canvas = lookWallpaperSeams.canvas(display)
        else { return wallpaper.name(forScreen: number) }
        return fitting(wallpaper, canvas: canvas, number: number)?.name
    }

    /// The number `screen` holds in `liveScreenOrder`, which picks
    /// its picture of a per-screen look; 1 where it holds none.
    public func screenNumber(of screen: NSScreen) -> Int {
        guard let id = screen.kiwiDisplayID,
            let display = state.workspaces.allDisplays.first(where: {
                $0.id == id
            })
        else { return 1 }
        return liveScreenOrder.number(of: display.fingerprint) ?? 1
    }
}
