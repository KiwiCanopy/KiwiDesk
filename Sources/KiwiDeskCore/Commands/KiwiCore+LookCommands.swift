import Foundation

/// The `look.*` verbs (#1685 ▸ Ruling 6b): list, read, wear, save
/// and delete looks from Lua, the CLI and `kiwidesk mcp`. A wear is
/// live only — `save_profile` or `keep_settings` stores it, through
/// the shared-look doors (Ruling 4) — and a save never overwrites.
/// A wear that must also WRITE takes `writeThroughLiveProfile`, as
/// the tour's paint does, never a grown `wearLook`.
extension KiwiCore {
    func lookCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "look.list":
            return .ok(lookList())
        case "look.current":
            return .ok(currentLook())
        case "look.apply":
            guard let name = Self.libraryName(args) else { return noName }
            let keeps = args.count > 1 ? args[1].boolValue : false
            guard let keeps else { return .fail("expected boolean") }
            switch libraryLook(named: name) {
            case .success(let look):
                wearLook(look, keepingColors: keeps)
                return .ok()
            case .failure(let refusal):
                return refusal.response
            }
        case "look.save":
            return saveLiveLook(args)
        case "look.delete":
            return deleteLook(args)
        case "look.rename":
            return runRenameLook(args)
        case Self.exportLookCommand:
            return runExportLook(args)
        case Self.importLookCommand:
            return runImportLook(args)
        case Self.setLookWallpaperCommand:
            return runSetLookWallpaper(args)
        case Self.setLookSharedCommand:
            return runSetLookShared(args)
        case "look.show_picker":
            // The picker is the GUI's; no window moves (#3038).
            uiBridge.onLookShowPicker()
            return .ok()
        default:
            return .fail("unknown command: \(command)")
        }
    }

    /// Every look, bundled first, and how far each is worn.
    private func lookList() -> JSONValue {
        let settings = tiler.settings
        let bundled = bundledLooks.map { ($0, true) }
        let saved = lookLibrary.userLooks().map { ($0, false) }
        let looks = (bundled + saved).map(\.0)
        let rows: [JSONValue] = (bundled + saved).map { look, isBundled in
            var row: [String: JSONValue] = [
                "name": .string(look.name),
                "bundled": .bool(isBundled),
            ]
            if let worn = look.match(settings, among: looks).wireName {
                row["worn"] = .string(worn)
            }
            return .object(row)
        }
        return .object(["looks": .array(rows)])
    }

    /// The worn look, the setter of each path, and whose look it
    /// is: a profile that follows the shared look shares it with
    /// every follower.
    private func currentLook() -> JSONValue {
        let body = LookBody(of: tiler.settings)
        let follows = liveWearsSharedLook
        var setters: [String: JSONValue] = [:]
        for path in LookKeys.all + ColorPaletteKeys.all {
            if let command = APIReference.lookSetter(for: path) {
                setters[path] = .string(command)
            }
        }
        let followers =
            follows
            ? followingProfiles().map { JSONValue.string($0.name) }
            : []
        let standing: [String: JSONValue] = [
            "setters": .object(setters),
            "profile": profiles.currentName.map { .string($0) } ?? .null,
            "follows_shared_look": .bool(follows),
            "followers": .array(followers),
        ]
        return .object(lookPayload(body).merging(standing) { $1 })
    }

    /// A bundled look, else a saved one, by exact name; a library
    /// that cannot be read says so rather than naming no look.
    func libraryLook(
        named name: String
    ) -> Result<ShelfLook, LookRefusal> {
        if let bundled = bundledLooks.first(where: { $0.name == name }) {
            return .success(bundled)
        }
        guard let saved = try? lookLibrary.libraryLooks() else {
            return .failure(.unreadable)
        }
        guard let look = saved.first(where: { $0.name == name }) else {
            return .failure(.unknown(name))
        }
        return .success(look.admitted)
    }

    /// Picks `look` over the live settings and nothing else: no
    /// file is written, so the change stays unkept (Ruling 4).
    /// `keepingColors` keeps the colours worn now, as Settings' Keep
    /// previous colors does, in the one write (#4368).
    func wearLook(_ look: ShelfLook, keepingColors: Bool = false) {
        let before = tiler.settings.lookWallpaper
        var settings = tiler.settings
        look.pick(into: &settings)
        if keepingColors {
            let colors = ColorPaletteKeys.extract(from: tiler.settings)
            ColorPalette(name: "", colors: colors).apply(to: &settings)
        }
        tiler.settings = settings
        reassertWallpaper(ifUnchangedFrom: before)
        // An explicit apply (§5): a look can move the shelf's edge.
        retile(pass: .apply)
    }

    private func saveLiveLook(_ args: [JSONValue]) -> CommandResponse {
        guard let name = Self.libraryName(args) else { return noName }
        switch lookNameVerdict(name) {
        case .bundled:
            return .fail("a bundled look is named \(name)")
        case .overwrites:
            return .fail(
                "a look named \(name) exists; delete it first"
            )
        case .free, .blank, .taken:
            break
        }
        do {
            try saveLook(named: name, from: tiler.settings)
            onLookLibraryChanged()
            return .ok()
        } catch {
            return .fail("could not save look: \(error)")
        }
    }

    private func deleteLook(_ args: [JSONValue]) -> CommandResponse {
        guard let name = Self.libraryName(args) else { return noName }
        let library = lookLibrary
        if library.isBuiltinName(name) {
            return .fail("a bundled look cannot be deleted")
        }
        do {
            try deleteLook(name)
            onLookLibraryChanged()
            return .ok()
        } catch LookStore.StoreError.notFound {
            return LookRefusal.unknown(name).response
        } catch LookStore.StoreError.unreadableLibrary {
            return LookRefusal.unreadable.response
        } catch {
            return .fail("could not delete look: \(error)")
        }
    }

    private var noName: CommandResponse { .fail("expected a look name") }
}

/// Why a look verb found no look to act on.
enum LookRefusal: Error {
    case unknown(String)
    case unreadable

    var response: CommandResponse {
        switch self {
        case .unknown(let name): .fail("unknown look: \(name)")
        case .unreadable: .fail("the look library cannot be read")
        }
    }
}
