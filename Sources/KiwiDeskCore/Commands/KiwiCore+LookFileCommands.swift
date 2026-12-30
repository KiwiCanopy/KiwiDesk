import Foundation

/// `look.rename`, `look.export` and `look.import` (#4361), through
/// the doors My looks takes. The two file verbs are CLI only
/// (`cliOnly`): an `init.lua` importing would add a copy on every
/// load.
extension KiwiCore {
    nonisolated public static let exportLookCommand = "look.export"
    nonisolated public static let importLookCommand = "look.import"
    /// Carries the look's pictures into the file, or out of it.
    nonisolated public static let includeWallpaperFlag =
        "--include-wallpaper"

    func runRenameLook(_ args: [JSONValue]) -> CommandResponse {
        guard let old = Self.libraryName(args) else {
            return .fail("expected a look name")
        }
        guard let new = Self.libraryName(Array(args.dropFirst())) else {
            return .fail("expected a new look name")
        }
        guard !lookLibrary.isBuiltinName(old) else {
            return .fail("a bundled look cannot be renamed")
        }
        if case .failure(let refusal) = libraryLook(named: old) {
            return refusal.response
        }
        do {
            try renamePickedLook(from: old, to: new)
            return .ok()
        } catch let refusal as LibraryNameRefusal {
            return .fail(refusal.verdict.reason(of: "look", new))
        } catch {
            return .fail("could not rename look: \(error)")
        }
    }

    func runExportLook(_ args: [JSONValue]) -> CommandResponse {
        let parsed = LibraryFileArguments(
            args,
            named: "look",
            flag: Self.includeWallpaperFlag
        )
        switch parsed {
        case .failure(let refusal):
            return refusal
        case .success(let name, let url, let carries):
            switch libraryLook(named: name) {
            case .failure(let refusal):
                return refusal.response
            case .success(let look):
                return export(look, to: url, includingWallpaper: carries)
            }
        }
    }

    private func export(
        _ look: ShelfLook,
        to url: URL,
        includingWallpaper carries: Bool
    ) -> CommandResponse {
        let written: Set<String>
        do {
            written = try exportLook(
                look,
                to: url,
                includingWallpaper: carries
            )
        } catch {
            return .fail("the file could not be written")
        }
        let held = Set(look.wallpaper?.names ?? [])
        let picture = LookPictureOutcome(
            asked: carries,
            moved: written.count,
            of: held.count
        )
        return .ok(
            .object([
                "path": .string(url.path),
                "wallpaper": .string(picture.rawValue),
            ])
        )
    }

    func runImportLook(_ args: [JSONValue]) -> CommandResponse {
        let parsed = LibraryFileArguments(
            args,
            named: nil,
            flag: Self.includeWallpaperFlag
        )
        guard case .success(_, let url, let carries) = parsed else {
            if case .failure(let refusal) = parsed { return refusal }
            return .fail("expected a file path")
        }
        do {
            // A file may name a picture it does not carry.
            let offered =
                lookFileCarriesWallpaper(at: url)
                ? try lookLibrary.importLook(from: url).wallpaper : nil
            let look = try importLook(
                from: url,
                fallbackName: Self.fileStem(url),
                withWallpaper: carries
            )
            onLookLibraryChanged()
            let picture = LookPictureOutcome(
                asked: carries,
                moved: Set(look.wallpaper?.names ?? []).count,
                of: Set(offered?.names ?? []).count
            )
            return .ok(
                .object([
                    "look": .string(look.name),
                    "wallpaper": .string(picture.rawValue),
                ])
            )
        } catch LookStore.StoreError.invalidFile {
            return Self.unreadable(url, orNo: "look")
        } catch LookStore.StoreError.newerLookFile {
            return .fail("the look file comes from a newer KiwiDesk")
        } catch LookStore.StoreError.unreadableLibrary {
            return LookRefusal.unreadable.response
        } catch {
            return .fail("could not import look: \(error)")
        }
    }

    /// Which of the two went wrong with a file no store could decode.
    static func unreadable(
        _ url: URL,
        orNo noun: String
    ) -> CommandResponse {
        FileManager.default.isReadableFile(atPath: url.path)
            ? .fail("the file is not a KiwiDesk \(noun)")
            : .fail("the file could not be read")
    }

    /// What an entry with no name of its own is called.
    static func fileStem(_ url: URL) -> String {
        url.deletingPathExtension().lastPathComponent
    }
}

/// What became of a look's pictures on the way into a file or out of
/// one, as the reply spells it.
enum LookPictureOutcome: String {
    case included
    /// Asked for, but a picture is not here or cannot be decoded.
    case incomplete
    case leftOut = "left_out"
    case none

    init(asked: Bool, moved: Int, of held: Int) {
        if held == 0 {
            self = .none
        } else if !asked {
            self = .leftOut
        } else {
            self = moved >= held ? .included : .incomplete
        }
    }
}

extension LibraryNameVerdict {
    /// Why `name` was refused, as a command says it.
    func reason(of noun: String, _ name: String) -> String {
        switch self {
        case .bundled: return "a bundled \(noun) is named \(name)"
        case .taken, .overwrites: return "a \(noun) named \(name) exists"
        case .blank, .free: return "expected a \(noun) name"
        }
    }
}
