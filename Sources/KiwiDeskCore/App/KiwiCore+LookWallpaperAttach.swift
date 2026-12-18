import Foundation

/// What Use Current Wallpaper found on one screen (#3478): Core
/// names it, the GUI narrates it.
public enum CurrentWallpaperOutcome: Error, Equatable, Sendable {
    /// The picture is stored for this screen.
    case stored
    /// The wallpaper is no picture file (a `.madesktop`, an Aerial,
    /// a colour, or a type looks do not carry).
    case notPictureFile
    /// The screen shows a full-screen app's Space; the look keeps
    /// what it held for this screen.
    case fullScreenSpace
    /// macOS refused the folder-access prompt.
    case accessRefused
    /// No file is at the path macOS reports, though its copy may
    /// still show (#3699).
    case missing
    /// The file could not be read.
    case unreadable
}

/// Attaching, replacing and removing a saved look's picture
/// (#3478 ▸ menu ruling): the one door every route takes. A look
/// the screen wears takes the change at once.
extension KiwiCore {
    /// Stores `wallpaper` on saved look `name`, nil detaching every
    /// picture. Where the live settings wear that look, the live
    /// profile takes it too, which sets the picture (a detach sets
    /// nothing). Throws the store's refusal.
    public func setLookWallpaper(
        _ wallpaper: LookWallpaper?,
        of name: String
    ) throws {
        let library = lookLibrary
        guard
            var look = try library.libraryLooks().first(where: {
                $0.name == name
            })
        else { throw LookStore.StoreError.notFound(name) }
        let worn = wears(look, in: tiler.settings)
        let replaced = look.wallpaper?.names ?? []
        look.wallpaper = wallpaper
        try library.save(look)
        onLookLibraryChanged()
        if worn { wearPicture(wallpaper, of: look) }
        trashUnnamedWallpapers(replaced)
    }

    /// Puts `wallpaper` on the live settings and the live profile,
    /// which wear `look`'s paint; the hook sets it. A file or a draft
    /// wearing another look keeps that look's picture.
    func wearPicture(_ wallpaper: LookWallpaper?, of look: ShelfLook) {
        let admitted = wallpaper?.admitted
        let paint = look.admitted
        tiler.settings.lookWallpaper = admitted
        writeThroughLiveProfile(
            .settings {
                guard paint.match($0) == .applied else { return }
                $0.lookWallpaper = admitted
            }
        )
    }

    /// Copies `data` into the library and attaches it to look `name`
    /// for every screen (Choose Wallpaper…, a drop). The over-32 MB
    /// question is the caller's, asked before (`largeBytes`).
    public func chooseLookWallpaper(
        _ data: Data,
        for name: String
    ) throws {
        let picture = try wallpaperLibrary.add(data)
        try setLookWallpaper(.all(picture), of: name)
    }

    /// Stores what each connected screen shows now on look `name`
    /// (Use Current Wallpaper): a look's drawing where every screen
    /// shows it (#4048), else one picture when every screen shows the
    /// same file, one per screen number otherwise. Answers per screen
    /// number.
    public func useCurrentWallpaper(
        for name: String
    ) async -> [Int: CurrentWallpaperOutcome] {
        let held = userLooks.first { $0.name == name }?.wallpaper
        let read = await readCurrentWallpaper(keeping: held, for: name)
        if let wallpaper = read.wallpaper {
            do {
                try setLookWallpaper(wallpaper, of: name)
            } catch {
                onLog("use current wallpaper: \(name) not saved: \(error)")
                return read.outcomes.mapValues { _ in .unreadable }
            }
        }
        return read.outcomes
    }

    /// Copies what each connected screen shows now into the library
    /// and names it on no look yet (#3925); a screen showing a
    /// full-screen app keeps `held`'s picture. Reading a file outside
    /// KiwiDesk's folders may raise macOS's folder-access prompt, a
    /// deliberate click's, so the reads run off the main actor.
    func readCurrentWallpaper(
        keeping held: LookWallpaper?,
        for name: String
    ) async -> (
        wallpaper: LookWallpaper?, outcomes: [Int: CurrentWallpaperOutcome]
    ) {
        let desk = lookWallpaperSeams.desk
        var picks: [Int: String] = [:]
        var outcomes: [Int: CurrentWallpaperOutcome] = [:]
        var reads: [(Int, URL)] = []
        let worn = held.map(asWorn)
        // Twins share a fingerprint, so never ask the order by it.
        let screens = numberedScreens(state.workspaces.allDisplays)
        for (number, display) in screens {
            guard screenShowsUserSpace(on: display.id) else {
                outcomes[number] = .fullScreenSpace
                if let kept = worn.flatMap({
                    wallpaperName($0, on: display.id)
                }) {
                    picks[number] = kept
                }
                continue
            }
            guard let url = desk.current(display.id) else {
                outcomes[number] = .notPictureFile
                continue
            }
            if let own = wallpaperCopies.libraryName(of: url),
                wallpaperLibrary.has(own)
            {
                picks[number] = own
                outcomes[number] = .stored
            } else {
                reads.append((number, url))
            }
        }
        let library = wallpaperLibrary
        for (number, url) in reads {
            let read = Task.detached {
                Self.readPicture(at: url, into: library)
            }
            switch await read.value {
            case .success(let picture):
                picks[number] = picture
                outcomes[number] = .stored
            case .failure(let outcome):
                outcomes[number] = outcome
            }
        }
        for (number, outcome) in outcomes.sorted(by: { $0.key < $1.key }) {
            onLog(
                "use current wallpaper: \(name) screen \(number): \(outcome)"
            )
        }
        if let drawing = drawingShown(on: picks, outcomes) {
            return (drawing, outcomes)
        }
        picks = LookWallpaper.filled(picks, upTo: screens.last?.number)
        return (Self.collapsed(picks), outcomes)
    }

    /// The look drawing every screen shows a picture of (#4048), kept
    /// whole so a screen of a new shape is drawn for: the live one,
    /// else a saved look's, holding only the pictures this Mac has.
    /// Names are content hashes, so holding the name is showing the
    /// drawing. Nil where a screen shows anything else or a full-
    /// screen app, whose outcome promises the look keeps its own.
    private func drawingShown(
        on picks: [Int: String],
        _ outcomes: [Int: CurrentWallpaperOutcome]
    ) -> LookWallpaper? {
        guard !outcomes.isEmpty,
            outcomes.values.allSatisfy({ $0 == .stored })
        else { return nil }
        let shown = Set(picks.values)
        let library = wallpaperLibrary
        let held =
            [tiler.settings.lookWallpaper]
            + userLooks.map(\.wallpaper)
        for case .drawn(let look, let map)? in held
        where !shown.isDisjoint(with: map.values) {
            guard case .drawn(_, let worn) = asWorn(.drawn(look: look, map))
            else { continue }
            let here = worn.filter { library.has($0.value) }
            if shown.isSubset(of: here.values) {
                return .drawn(look: look, here)
            }
        }
        return nil
    }

    /// One picture where every entry names the same file, else the
    /// map; nil for no entry.
    nonisolated static func collapsed(_ picks: [Int: String]) -> LookWallpaper?
    {
        let names = Set(picks.values)
        guard let first = names.first else { return nil }
        return names.count == 1 ? .all(first) : .perScreen(picks)
    }

    /// Reads the wallpaper file at `url` into `library`.
    nonisolated static func readPicture(
        at url: URL,
        into library: WallpaperLibrary
    ) -> Result<String, CurrentWallpaperOutcome> {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch let error as CocoaError
            where error.code == .fileReadNoPermission
        {
            return .failure(.accessRefused)
        } catch let error as CocoaError
            where error.code == .fileReadNoSuchFile
        {
            return .failure(.missing)
        } catch {
            return .failure(.unreadable)
        }
        do {
            return .success(try library.add(data))
        } catch WallpaperLibrary.Refusal.notAPicture {
            return .failure(.notPictureFile)
        } catch {
            return .failure(.unreadable)
        }
    }
}
