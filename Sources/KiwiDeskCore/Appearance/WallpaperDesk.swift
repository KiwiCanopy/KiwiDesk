import AppKit
import Foundation

/// The machine half of a look's picture (#3478): reading which
/// picture a screen shows and setting one, through the public
/// `NSWorkspace` calls alone. A set reaches the screen's CURRENT
/// Desktop only, and outlives KiwiDesk. Both `makeTestCore` twins
/// pin `refused`, since a set is a write macOS keeps.
struct WallpaperDesk {
    /// The picture `display` shows now: the URL macOS reports,
    /// never the file, so it raises no folder prompt.
    var current: @MainActor (DisplayID) -> URL?
    /// Sets `url` on `display`'s current Desktop; whether macOS took
    /// the call (the read-back is its confirmation).
    var set: @MainActor (URL, DisplayID) -> Bool
    /// How `display`'s picture is laid on it, nil for no screen.
    var fit: @MainActor (DisplayID) -> WallpaperFit? = { _ in nil }

    static let live = WallpaperDesk(
        current: { display in
            TilingEngine.screen(for: display).flatMap {
                NSWorkspace.shared.desktopImageURL(for: $0)
            }
        },
        set: { url, display in
            guard let screen = TilingEngine.screen(for: display) else {
                return false
            }
            // Keeps the screen's own scaling and fill colour.
            let options =
                NSWorkspace.shared.desktopImageOptions(
                    for: screen
                ) ?? [:]
            do {
                try NSWorkspace.shared.setDesktopImageURL(
                    url,
                    for: screen,
                    options: options
                )
                return true
            } catch {
                return false
            }
        },
        fit: { display in
            TilingEngine.screen(for: display).map {
                WallpaperFit(
                    NSWorkspace.shared.desktopImageOptions(for: $0) ?? [:]
                )
            }
        }
    )

    static let refused = WallpaperDesk(
        current: { _ in nil },
        set: { _, _ in false }
    )
}

/// The copies macOS wears (#3478 ▸ Library): a folder on this Mac
/// holding the pictures last set, so a library cleanup, a reset or
/// a sync deletion never pulls a picture off screen.
struct WallpaperMachineCopies {
    let directory: URL

    init(machineDirectory: URL) {
        directory = machineDirectory.appendingPathComponent(
            "wallpaper",
            isDirectory: true
        )
    }

    /// Where the copy of `name` lives.
    func url(of name: String) -> URL {
        directory.appendingPathComponent(name)
    }

    /// The library name `url` is this Mac's copy of, nil for any
    /// other picture: the one "is this our copy" answer, read from
    /// the URL alone and opening no file (#3478).
    func libraryName(of url: URL) -> String? {
        let name = url.lastPathComponent
        guard LookWallpaper.isLibraryName(name),
            url.deletingLastPathComponent().standardizedFileURL.path
                == directory.standardizedFileURL.path
        else { return nil }
        return name
    }

    /// Copies each of `names` in from `library`, then drops every
    /// other copy the library no longer holds, so a picture is pulled
    /// off a Desktop only once no look keeps it. Answers the names
    /// now here.
    @discardableResult
    func keep(
        _ names: Set<String>,
        from library: WallpaperLibrary
    ) -> Set<String> {
        let files = FileManager.default
        try? files.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        var here: Set<String> = []
        for name in names {
            let copy = url(of: name)
            if files.fileExists(atPath: copy.path) {
                here.insert(name)
                continue
            }
            if (try? files.copyItem(at: library.url(of: name), to: copy))
                != nil
            {
                here.insert(name)
            }
        }
        let present =
            (try? files.contentsOfDirectory(atPath: directory.path))
            ?? []
        for stale in present
        where !names.contains(stale) && !library.has(stale) {
            try? files.removeItem(at: url(of: stale))
        }
        return here
    }
}

/// A screen's size as a drawn wallpaper fills it (#3925).
public struct ScreenCanvas: Sendable, Equatable {
    public let points: CGSize
    public let scale: CGFloat

    public init(points: CGSize, scale: CGFloat) {
        self.points = points
        self.scale = scale
    }

    public var pixels: CGSize {
        CGSize(
            width: (points.width * scale).rounded(),
            height: (points.height * scale).rounded()
        )
    }

    /// Whether a picture of `size` pixels fills this screen: of its
    /// shape within 1 %, and no smaller. A larger one fits too, so a
    /// lower resolution draws nothing new.
    func isCovered(by size: CGSize) -> Bool {
        guard size.height > 0, pixels.height > 0 else { return false }
        let shape = size.width / size.height
        let own = pixels.width / pixels.height
        return abs(shape / own - 1) < 0.01
            && size.width >= pixels.width * 0.99
    }
}

/// Draws a shipped look's background by the look's name, nil for a
/// name it has no drawing for. It takes a second or more at 6K, so it
/// leaves the main actor free in between, and a cancelled task stops
/// it with nil.
public typealias LookDrawer =
    @MainActor (String, TilingSettings, ScreenCanvas) async -> CGImage?

/// A look's picture's machine touches (#3478), in one home: the
/// wallpaper reads and sets, whether a set is armed yet, the
/// drawing under way and the screens wearing it (#3925), and the Trash.
/// Both `makeTestCore` twins pin `desk` to `refused` and `trash` to
/// a plain delete, since a set outlives this process and a suite
/// must never fill the developer's Trash.
@MainActor
final class LookWallpaperSeams {
    var desk = WallpaperDesk.live
    /// False until boot's config load ran: a launch is no wear.
    var armed = false
    /// The size of the screen `display` shows on, nil for none.
    var canvas: @MainActor (DisplayID) -> ScreenCanvas? = { display in
        TilingEngine.screen(for: display).map {
            ScreenCanvas(points: $0.frame.size, scale: $0.backingScaleFactor)
        }
    }
    /// Reads a wallpaper's file, off the main actor (#4528).
    var read: @Sendable (URL, WallpaperFit, CGSize) -> WindowPicture? =
        WindowPicture.wallpaper
    /// Draws shipped look `name`'s background in the settings'
    /// colours (#3925); the app installs it, so Core never draws.
    var draw: LookDrawer = { _, _, _ in nil }
    /// The running draw for screens the worn look has none for.
    var drawing: Task<Void, Never>?
    /// The worn drawing is gaining a screen, which is no wear.
    var extending = false
    /// The screens that took the live wallpaper since it was worn, by
    /// `wallpaperIdentity`; nil before the first screen report.
    var dressed: Set<String>?
    /// What the last whole set did, by screen number.
    var outcomes: [Int: WallpaperSetOutcome] = [:]
    /// The picture last sent to each screen: macOS shows it 235–480 ms
    /// later (#3478), and the settings may have moved on by then. Past
    /// `landing` an entry is history, whatever the screen shows.
    var sent: [DisplayID: (name: String, at: Date)] = [:]
    static let landing: TimeInterval = 1
    /// The read-back poll's next look, 40 ms on; a test steps it.
    var later: (@escaping @MainActor () -> Void) -> Void = { step in
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
            MainActor.assumeIsolated { step() }
        }
    }
    var trash: (URL) throws -> Void = {
        try FileManager.default.trashItem(at: $0, resultingItemURL: nil)
    }
}
