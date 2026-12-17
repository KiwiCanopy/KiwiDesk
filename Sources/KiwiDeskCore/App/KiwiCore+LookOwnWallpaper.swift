import Foundation

/// What "Wear with Wallpaper" does for one shipped look (#3977).
public enum OwnWallpaperCopy: Sendable, Equatable {
    /// No unchanged copy yet: it saves one under this name.
    case saves(as: String)
    /// This saved copy carries the look's own drawing already.
    case wears(ShelfLook)
    /// That copy is on now, its wallpaper too. It shares the shipped
    /// look's card.
    case worn(ShelfLook)
}

/// The saved looks that are a shipped look plus its own drawing and
/// nothing else (#3977): read once from saved values, so one press
/// more saves no second copy and the look picker shows one card for
/// both.
public struct OwnWallpaperCopies: Sendable {
    private var answers: [String: OwnWallpaperCopy] = [:]
    /// The shipped look of each copy whose name is still the one it was
    /// saved under, by that name: what the picker's one card covers.
    public private(set) var covered: [String: String] = [:]

    public init() {}

    /// The answer for `look`, by name: ask only for a shipped look.
    public subscript(look: ShelfLook) -> OwnWallpaperCopy? {
        answers[look.name]
    }

    /// `saved` are admitted looks in stored order; `pictureIsOn` says
    /// whether `worn`'s wallpaper is set, as a look can match by paint
    /// alone; `has` says whether a
    /// wallpaper's pictures are in the library.
    init(
        bundled: [ShelfLook],
        saved: [ShelfLook],
        worn: ShelfLook?,
        pictureIsOn: Bool,
        has: (LookWallpaper) -> Bool
    ) {
        let shipped = Dictionary(
            bundled.map { ($0.name, $0.admitted) },
            uniquingKeysWith: { first, _ in first }
        )
        var copies: [String: [ShelfLook]] = [:]
        for copy in saved {
            // The drawing names the one shipped look to compare with.
            guard case .drawn(let name, _)? = copy.wallpaper,
                let look = shipped[name], copy.isPainted(as: look),
                copy.wallpaper.map(has) == true
            else { continue }
            copies[name, default: []].append(copy)
            if Self.isNumbered(copy.name, from: name) {
                covered[copy.name] = name
            }
        }
        let taken = Set(saved.map(\.name) + bundled.map(\.name))
        for look in bundled {
            let own = copies[look.name] ?? []
            let copy =
                own.first { $0 == worn }
                ?? own.first { covered[$0.name] != nil } ?? own.first
            answers[look.name] =
                copy.map {
                    pictureIsOn && $0 == worn && covered[$0.name] != nil
                        ? .worn($0) : .wears($0)
                }
                ?? .saves(as: Self.freeName(look.name, taken))
        }
    }

    /// Whether `name` is `base N`, as `KiwiCore.uniqueName` counts.
    static func isNumbered(_ name: String, from base: String) -> Bool {
        guard name.hasPrefix(base + " "),
            let number = Int(name.dropFirst(base.count + 1))
        else { return false }
        return number >= 2 && name == "\(base) \(number)"
    }

    private static func freeName(_ base: String, _ taken: Set<String>)
        -> String
    {
        KiwiCore.uniqueName(base: base) { taken.contains($0) }
    }
}

extension ShelfLook {
    /// Whether both paint alike by their stored values. A shipped look
    /// takes its bar thickness from the main screen's height
    /// (`StarterSetup`), so a copy saved on another screen still counts.
    func isPainted(as look: ShelfLook) -> Bool {
        guard colors == look.colors else { return false }
        guard style != look.style else { return true }
        let key = "kiwishelf.thickness"
        var (mine, theirs) = (style, look.style)
        let sized = StarterSetup.thicknesses
        guard let own = mine.removeValue(forKey: key), sized.contains(own),
            let other = theirs.removeValue(forKey: key),
            sized.contains(other)
        else { return false }
        return mine == theirs
    }
}

extension KiwiCore {
    /// The one finding of copies that only add their shipped look's own
    /// drawing, among `saved`, the library as `userLooks` reads it. It
    /// opens no picture.
    public func ownWallpaperCopies(
        among saved: [ShelfLook],
        worn: ShelfLook?
    ) -> OwnWallpaperCopies {
        OwnWallpaperCopies(
            bundled: bundledLooks,
            saved: saved,
            worn: worn,
            pictureIsOn: worn?.holdsPicture(of: tiler.settings) == true,
            has: { !awaitsSync($0) }
        )
    }

    /// Shipped `look` with its own drawing: the unchanged copy that
    /// carries it, else a new one (#3977). Nil where none can be drawn
    /// or the task was cancelled, which saves nothing.
    public func lookWithOwnWallpaper(
        _ look: ShelfLook
    ) async throws -> (look: ShelfLook, isNew: Bool)? {
        if let copy = ownWallpaperCopy(of: look) { return (copy, false) }
        guard let drawing = await drawing(ofShipped: look) else { return nil }
        // Settings and the picker may draw one look at the same time.
        let copy = ownWallpaperCopy(of: look)
        guard copy == nil, !Task.isCancelled else {
            trashUnnamedWallpapers(drawing.names)
            return Task.isCancelled ? nil : copy.map { ($0, false) }
        }
        return (try copyLook(look, carrying: drawing), true)
    }

    private func ownWallpaperCopy(of look: ShelfLook) -> ShelfLook? {
        let copies = ownWallpaperCopies(
            among: userLooks,
            worn: wornLibraryLook
        )
        switch copies[look] {
        case .wears(let copy), .worn(let copy): return copy
        case .saves, nil: return nil
        }
    }
}
