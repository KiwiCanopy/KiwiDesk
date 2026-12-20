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
                !self.lookWallpaperSeams.extending
            else { return }
            guard let wallpaper else {
                // No look wants the running drawing any more.
                self.lookWallpaperSeams.drawing?.cancel()
                return
            }
            self.setWallpaper(wallpaper)
        }
    }

    /// Sets `wallpaper` on each connected screen's current Desktop:
    /// screen k wears its own entry, else the lowest-numbered one,
    /// numbered by `liveScreenOrder` (#3647), or by a saved setup of
    /// the size they were stored for (`renumbered(_:)`, #3954). A
    /// look's own drawing goes by the screen's shape instead, and a
    /// screen it has none for is drawn one (#3925). Answers per
    /// screen number.
    @discardableResult
    func setWallpaper(
        _ wallpaper: LookWallpaper
    ) -> [Int: WallpaperSetOutcome] {
        let worn = asWorn(wallpaper)
        let waits = awaitsSync(worn)
        lookWallpaperSeams.dressed = []
        var wanted: [ScreenPicture] = []
        var outcomes: [Int: WallpaperSetOutcome] = [:]
        for display in state.workspaces.allDisplays {
            guard let number = screenNumber(of: display.id) else { continue }
            if let name = wallpaperName(worn, on: display.id) {
                wanted.append((display.id, number, name))
            } else {
                outcomes[number] = waits ? .notInLibrary : .drawing
            }
        }
        if !outcomes.isEmpty {
            onLog("wallpaper: \(outcomes.sorted { $0.key < $1.key })")
        }
        outcomes.merge(setWallpapers(wanted)) { _, new in new }
        lookWallpaperSeams.outcomes = outcomes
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
            if [.set, .alreadyShown].contains(outcomes[number]) {
                lookWallpaperSeams.dressed?.insert(
                    wallpaperIdentity(display)
                )
            }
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
        guard desk.set(wallpaperCopies.url(of: name), display) else {
            return .refused
        }
        lookWallpaperSeams.sent[display] = (name, wallClock())
        return .set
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
            let worn = tiler.settings.lookWallpaper.map(asWorn),
            wallpaperShown(worn) == false
        else { return ready() }
        pollWallpaper(until: { $0.wallpaperShown(worn) }, ready: ready)
    }

    /// The picture each screen was sent too recently for macOS to
    /// report it yet.
    func landingWallpapers() -> [DisplayID: String] {
        let oldest = wallClock() - LookWallpaperSeams.landing
        return lookWallpaperSeams.sent.filter { $0.value.at > oldest }
            .mapValues(\.name)
    }

    /// Calls `ready` once every screen shows the picture just sent to
    /// it, whatever the settings carry since; as `awaitWallpaperShown`
    /// otherwise.
    func awaitSentWallpaper(ready: @escaping @MainActor () -> Void) {
        let sent = landingWallpapers()
        let landed: @MainActor (KiwiCore) -> Bool = { core in
            core.state.workspaces.allDisplays.allSatisfy { display in
                guard let name = sent[display.id],
                    core.screenShowsUserSpace(on: display.id)
                else { return true }
                return core.lookWallpaperSeams.desk.current(display.id)
                    .flatMap(core.wallpaperCopies.libraryName) == name
            }
        }
        guard lookWallpaperSeams.armed, !landed(self) else {
            return ready()
        }
        pollWallpaper(until: landed, ready: ready)
    }

    private func pollWallpaper(
        until shown: @escaping @MainActor (KiwiCore) -> Bool,
        left: Int = 12,
        ready: @escaping @MainActor () -> Void
    ) {
        lookWallpaperSeams.later { [weak self] in
            guard let self else { return }
            guard left > 0, !shown(self) else { return ready() }
            pollWallpaper(until: shown, left: left - 1, ready: ready)
        }
    }

    /// Whether every user-Desktop screen shows its picture of
    /// `worn`, an `asWorn(_:)` wallpaper, read from the URLs and
    /// the pictures' headers.
    func wallpaperShown(_ worn: LookWallpaper) -> Bool {
        let desk = lookWallpaperSeams.desk
        return state.workspaces.allDisplays.allSatisfy { display in
            guard screenShowsUserSpace(on: display.id),
                let name = wallpaperName(worn, on: display.id),
                wallpaperLibrary.has(name)
            else { return true }
            return desk.current(display.id)
                .flatMap(wallpaperCopies.libraryName) == name
        }
    }

    /// The library picture `wallpaper` puts on `screen`, for a
    /// preview; the closest one while its own drawing is to be made.
    public func wallpaperName(
        _ wallpaper: LookWallpaper,
        on screen: NSScreen
    ) -> String? {
        screen.kiwiDisplayID.flatMap {
            wallpaperName(asWorn(wallpaper), on: $0)
        }
            ?? wallpaper.name(forScreen: 1)
    }
}
