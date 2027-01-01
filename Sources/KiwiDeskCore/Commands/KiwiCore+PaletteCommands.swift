import Foundation

/// The `palette.*` verbs (#4361), through the doors My palettes
/// takes. An apply is live only, as `look.apply` is; a save never
/// overwrites. The two file verbs are CLI only (`cliOnly`).
extension KiwiCore {
    nonisolated public static let exportPaletteCommand = "palette.export"
    nonisolated public static let importPaletteCommand = "palette.import"

    func paletteCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "palette.list":
            return .ok(paletteList())
        case "palette.apply":
            return applyPalette(args)
        case "palette.save":
            return saveLivePalette(args)
        case "palette.rename":
            return runRenamePalette(args)
        case "palette.delete":
            return runDeletePalette(args)
        case Self.exportPaletteCommand:
            return runExportPalette(args)
        case Self.importPaletteCommand:
            return runImportPalette(args)
        default:
            return .fail("unknown command: \(command)")
        }
    }

    /// Every palette, bundled first; several can be worn at once,
    /// since one is judged on the colours it sets.
    private func paletteList() -> JSONValue {
        let live = ColorPaletteKeys.extract(from: tiler.settings)
        let bundled = bundledPalettes.map { ($0, true) }
        let saved = userPalettes.map { ($0, false) }
        let rows: [JSONValue] = (bundled + saved).map { palette, isBundled in
            var row: [String: JSONValue] = [
                "name": .string(palette.name),
                "bundled": .bool(isBundled),
            ]
            if palette.isApplied(matching: live),
                let worn = LookMatch.applied.wireName
            {
                row["worn"] = .string(worn)
            }
            return .object(row)
        }
        return .object(["palettes": .array(rows)])
    }

    /// Colours move no window, so this repaints and runs no pass.
    private func applyPalette(_ args: [JSONValue]) -> CommandResponse {
        findPalette(args) { palette in
            palette.apply(to: &tiler.settings)
            repaintWithoutPass()
            return .ok()
        }
    }

    private func saveLivePalette(_ args: [JSONValue]) -> CommandResponse {
        guard let name = Self.libraryName(args) else { return noPaletteName }
        let verdict = paletteNameVerdict(name)
        guard verdict == .free else {
            return .fail(verdict.reason(of: "palette", name))
        }
        return changePalettes("save") {
            try savePalette(named: name, from: tiler.settings)
            return .ok()
        }
    }

    private func runRenamePalette(_ args: [JSONValue]) -> CommandResponse {
        findPalette(args) { palette in
            guard let new = Self.libraryName(Array(args.dropFirst())) else {
                return .fail("expected a new palette name")
            }
            guard !paletteLibrary.isBuiltinName(palette.name) else {
                return .fail("a bundled palette cannot be renamed")
            }
            return changePalettes("rename") {
                do {
                    try renamePalette(from: palette.name, to: new)
                    return .ok()
                } catch let refusal as LibraryNameRefusal {
                    return .fail(refusal.verdict.reason(of: "palette", new))
                }
            }
        }
    }

    private func runDeletePalette(_ args: [JSONValue]) -> CommandResponse {
        findPalette(args) { palette in
            guard !paletteLibrary.isBuiltinName(palette.name) else {
                return .fail("a bundled palette cannot be deleted")
            }
            return changePalettes("delete") {
                try deletePalette(palette.name)
                return .ok()
            }
        }
    }

    private func runExportPalette(_ args: [JSONValue]) -> CommandResponse {
        let parsed = LibraryFileArguments(args, named: "palette")
        guard case .success(let name, let url, _) = parsed else {
            if case .failure(let refusal) = parsed { return refusal }
            return noPaletteName
        }
        return findPalette([.string(name)]) { palette in
            do {
                try exportPalette(palette, to: url)
                return .ok(.object(["path": .string(url.path)]))
            } catch {
                return .fail("the file could not be written")
            }
        }
    }

    private func runImportPalette(_ args: [JSONValue]) -> CommandResponse {
        let parsed = LibraryFileArguments(args, named: nil)
        guard case .success(_, let url, _) = parsed else {
            if case .failure(let refusal) = parsed { return refusal }
            return .fail("expected a file path")
        }
        return changePalettes("import") {
            do {
                let palette = try importPalette(from: url)
                return .ok(.object(["palette": .string(palette.name)]))
            } catch PaletteStore.StoreError.invalidFile {
                return Self.unreadable(url, orNo: "palette")
            }
        }
    }

    /// Hands `act` the bundled or saved palette the first argument
    /// names; a library that cannot be read says so rather than
    /// naming none.
    private func findPalette(
        _ args: [JSONValue],
        _ act: (ColorPalette) -> CommandResponse
    ) -> CommandResponse {
        guard let name = Self.libraryName(args) else { return noPaletteName }
        if let bundled = bundledPalettes.first(where: { $0.name == name }) {
            return act(bundled)
        }
        guard let saved = try? paletteLibrary.libraryPalettes() else {
            return unreadablePalettes
        }
        guard let palette = saved.first(where: { $0.name == name }) else {
            return .fail("unknown palette: \(name)")
        }
        return act(palette)
    }

    /// Runs a library write and tells an open Settings window where
    /// it went through.
    private func changePalettes(
        _ verb: String,
        _ write: () throws -> CommandResponse
    ) -> CommandResponse {
        do {
            let response = try write()
            if response.isSuccess { settingsLink.onPalettesChanged() }
            return response
        } catch PaletteStore.StoreError.unreadableLibrary {
            return unreadablePalettes
        } catch {
            return .fail("could not \(verb) palette: \(error)")
        }
    }

    private var noPaletteName: CommandResponse {
        .fail("expected a palette name")
    }

    private var unreadablePalettes: CommandResponse {
        .fail("the palette library cannot be read")
    }
}
