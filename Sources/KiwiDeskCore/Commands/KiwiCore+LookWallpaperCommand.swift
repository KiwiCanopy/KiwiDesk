import Foundation

/// Where `look.set_wallpaper` takes a look's picture from (#4368).
public enum LookWallpaperSource: String, CaseIterable, Sendable {
    /// The file at the path that follows.
    case file
    /// What each connected screen shows now.
    case current
    /// The background a bundled look draws.
    case own
    /// Takes the picture off a saved look.
    case none
}

/// `look.set_wallpaper` (#4368), through the doors a look's wallpaper
/// menu takes: a bundled look gets a copy (#3925), and a worn look
/// takes the picture at once. CLI only, or each load would copy a
/// bundled look again. Reading a picture answers late.
extension KiwiCore {
    nonisolated public static let setLookWallpaperCommand =
        SlowCommand.setLookWallpaper.rawValue

    func runSetLookWallpaper(_ args: [JSONValue]) -> CommandResponse {
        guard let name = Self.libraryName(args) else {
            return .fail("expected a look name")
        }
        let look: ShelfLook
        switch libraryLook(named: name) {
        case .success(let found): look = found
        case .failure(let refusal): return refusal.response
        }
        guard args.count > 1,
            let source = args[1].stringValue
                .flatMap(LookWallpaperSource.init)
        else { return .expected(LookWallpaperSource.self) }
        guard args.count == (source == .file ? 3 : 2) else {
            return .fail(
                source == .file
                    ? "expected a file path"
                    : "\(source.rawValue) takes no path"
            )
        }
        let bundled = lookLibrary.isBuiltinName(look.name)
        switch source {
        case .file:
            return setPictureFile(args, on: look, bundled: bundled)
        case .current:
            return replyLater(.setLookWallpaper, args) { core in
                await core.setCurrentPicture(on: look, bundled: bundled)
            }
        case .own:
            guard bundled else {
                return .fail("only a bundled look has a wallpaper of its own")
            }
            return replyLater(.setLookWallpaper, args) { core in
                guard let drawing = await core.drawing(ofShipped: look) else {
                    return .fail("this look draws no wallpaper")
                }
                return core.attach(drawing, to: look, bundled: true)
            }
        case .none:
            guard !bundled else {
                return .fail("a bundled look carries no wallpaper")
            }
            return attach(nil, to: look, bundled: false)
        }
    }

    private func setPictureFile(
        _ args: [JSONValue],
        on look: ShelfLook,
        bundled: Bool
    ) -> CommandResponse {
        let parsed = Self.backupArguments(Array(args.dropFirst(2)), flag: "")
        guard case .success(let (url, _)) = parsed else {
            return parsed.refusal
        }
        let library = wallpaperLibrary
        return replyLater(.setLookWallpaper, args) { core in
            let read = await BlockingCall.run(qos: .userInitiated) {
                Self.readPicture(at: url, into: library).map { name in
                    (name: name, bytes: library.byteCount(of: name))
                }
            }
            switch read {
            case .failure(let outcome):
                return .fail(outcome.reason)
            case .success(let picture):
                var extra: [String: JSONValue] = [
                    "bytes": .number(Double(picture.bytes))
                ]
                // Settings asks first; a command answers instead.
                if WallpaperLibrary.isLarge(picture.bytes) {
                    extra["large"] = .bool(true)
                }
                return core.attach(
                    .all(picture.name),
                    to: look,
                    bundled: bundled,
                    extra
                )
            }
        }
    }

    private func setCurrentPicture(
        on look: ShelfLook,
        bundled: Bool
    ) async -> CommandResponse {
        let read = await readCurrentWallpaper(
            keeping: look.wallpaper,
            for: look.name
        )
        let screens = Dictionary(
            uniqueKeysWithValues: read.outcomes.map { number, outcome in
                (String(number), JSONValue.string(outcome.wireName))
            }
        )
        guard let wallpaper = read.wallpaper else {
            let reasons = read.outcomes.sorted { $0.key < $1.key }
                .map { "screen \($0.key): \($0.value.reason)" }
            return .fail(
                reasons.isEmpty
                    ? "no screen is connected"
                    : reasons.joined(separator: "; ")
            )
        }
        return attach(
            wallpaper,
            to: look,
            bundled: bundled,
            ["wallpaper_screens": .object(screens)]
        )
    }

    /// Puts `wallpaper` on the saved look, or on a copy of the bundled
    /// one, and answers the look that carries it. `kept` tells a worn
    /// look's picture that no profile file took, since the change
    /// report closed before this ran.
    private func attach(
        _ wallpaper: LookWallpaper?,
        to look: ShelfLook,
        bundled: Bool,
        _ extra: [String: JSONValue] = [:]
    ) -> CommandResponse {
        let worn = wears(look, in: tiler.settings)
        do {
            var name = look.name
            if bundled, let wallpaper {
                name = try copyLook(look, carrying: wallpaper).name
            } else {
                try setLookWallpaper(wallpaper, of: name)
            }
            var answer: [String: JSONValue] = [
                "look": .string(name),
                "copied": .bool(bundled),
            ]
            if worn { answer["kept"] = .bool(keepsLiveWallpaper) }
            return .ok(.object(answer.merging(extra) { $1 }))
        } catch LookStore.StoreError.notFound {
            return LookRefusal.unknown(look.name).response
        } catch LookStore.StoreError.unreadableLibrary {
            return LookRefusal.unreadable.response
        } catch {
            return .fail("could not save look: \(error)")
        }
    }

    /// Whether the live profile's file holds the live picture.
    private var keepsLiveWallpaper: Bool {
        guard let name = profiles.currentName,
            let stored = try? profiles.read(name: name)
        else { return false }
        return resolvedSettings(of: stored).lookWallpaper
            == tiler.settings.lookWallpaper
    }
}

extension WallpaperLibrary {
    /// Whether a picture of `bytes` is one Settings asks about first.
    static func isLarge(_ bytes: Int) -> Bool { bytes > largeBytes }

    /// The size of picture `name`, 0 while it is not here.
    func byteCount(of name: String) -> Int {
        let values = try? url(of: name)
            .resourceValues(forKeys: [.fileSizeKey])
        return values?.fileSize ?? 0
    }
}

extension CurrentWallpaperOutcome {
    /// The outcome as a reply spells it.
    var wireName: String {
        switch self {
        case .stored: return "stored"
        case .notPictureFile: return "not_picture_file"
        case .fullScreenSpace: return "full_screen_space"
        case .accessRefused: return "access_refused"
        case .missing: return "missing"
        case .unreadable: return "unreadable"
        }
    }

    /// Why no picture came of it, as a command says it.
    var reason: String {
        switch self {
        case .stored: return "the picture was stored"
        case .notPictureFile: return "the wallpaper is no picture file"
        case .fullScreenSpace: return "a full-screen app is in front of it"
        case .accessRefused: return "macOS refused access to the file"
        case .missing: return "no file is at that path"
        case .unreadable: return "the file could not be read"
        }
    }
}
