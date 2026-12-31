import Foundation

/// Global palette library store managing `palettes.json` (#375, #945, #606).
public final class PaletteStore {
    public enum StoreError: Error, Equatable {
        case reservedName(String)
        case notFound(String)
        case duplicateName(String)
        case invalidFile
        /// Unreadable or newer-format library (#945 review).
        case unreadableLibrary
    }

    private let fileURL: URL

    /// URL to `palettes.json` (#606).
    public var url: URL { fileURL }

    /// Where a migrated rewrite keeps the original (#1880), set by
    /// the core that owns the config directory; nil keeps none.
    var migrationBackups: URL?

    public init(directory: URL) {
        fileURL = directory.appendingPathComponent("palettes.json")
    }

    /// Read-only built-in palettes.
    public func builtins() -> [ColorPalette] {
        PaletteCatalog.bundled()
    }

    /// Decodes document, running `ConfigMigration` if needed (#945).
    private func readDocument() throws -> PaletteDocument? {
        guard var data = try? Data(contentsOf: fileURL) else {
            return nil
        }
        data = MigrationBackup.migrateInPlace(
            data,
            at: fileURL,
            backups: migrationBackups
        )
        guard
            let doc = try? JSONDecoder().decode(
                PaletteDocument.self,
                from: data
            )
        else { throw StoreError.unreadableLibrary }
        return doc
    }

    /// User palettes for mutating paths (throws on unreadable library, #945).
    public func libraryPalettes() throws -> [ColorPalette] {
        try readDocument()?.palettes ?? []
    }

    /// User palettes for read queries (defaults to empty on error).
    public func userPalettes() -> [ColorPalette] {
        (try? libraryPalettes()) ?? []
    }

    public func isBuiltinName(_ name: String) -> Bool {
        builtins().contains { $0.name == name }
    }

    public func hasUserPalette(_ name: String) -> Bool {
        userPalettes().contains { $0.name == name }
    }

    /// Saves or updates a user palette.
    public func save(_ palette: ColorPalette) throws {
        guard !isBuiltinName(palette.name) else {
            throw StoreError.reservedName(palette.name)
        }
        var palettes = try writableLibrary()
        if let index = palettes.firstIndex(where: {
            $0.name == palette.name
        }) {
            palettes[index] = palette
        } else {
            palettes.append(palette)
        }
        try write(palettes)
    }

    /// Bulk-replaces the user library on a backup restore (#606) —
    /// the one entry point whose input is untrusted, so it
    /// enforces every single-item invariant: a built-in's name is
    /// dropped, a duplicate keeps the first, unknown colour keys
    /// are filtered. Dropping rather than throwing — one bad entry
    /// must not fail a confirmed restore; the count says how many
    /// were refused. It deliberately does NOT read the existing
    /// library first: replacing an unreadable newer-format file is
    /// exactly the restore the user confirmed.
    @discardableResult
    public func replaceUserPalettes(
        with palettes: [ColorPalette]
    ) throws -> Int {
        let known = Set(ColorPaletteKeys.all)
        var seen: Set<String> = []
        var admissible: [ColorPalette] = []
        for palette in palettes {
            guard !isBuiltinName(palette.name),
                seen.insert(palette.name).inserted
            else { continue }
            admissible.append(
                ColorPalette(
                    name: palette.name,
                    colors: palette.colors.filter {
                        known.contains($0.key)
                    }
                )
            )
        }
        try write(admissible)
        return palettes.count - admissible.count
    }

    public func delete(_ name: String) throws {
        var palettes = try libraryPalettes()
        guard
            let index = palettes.firstIndex(where: {
                $0.name == name
            })
        else {
            throw StoreError.notFound(name)
        }
        palettes.remove(at: index)
        try write(palettes)
    }

    public func rename(from: String, to: String) throws {
        let verdict = LibraryNameVerdict.judge(
            to,
            renaming: from,
            bundled: isBuiltinName,
            saved: hasUserPalette
        )
        if verdict == .bundled { throw StoreError.reservedName(to) }
        if verdict == .taken { throw StoreError.duplicateName(to) }
        var palettes = try libraryPalettes()
        guard
            let index = palettes.firstIndex(where: {
                $0.name == from
            })
        else {
            throw StoreError.notFound(from)
        }
        palettes[index].name = to
        try write(palettes)
    }

    public func export(_ palette: ColorPalette, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [
            .prettyPrinted, .sortedKeys,
        ]
        try encoder.encode(palette).write(to: url, options: .atomic)
    }

    /// Imports a palette from a file URL, filtering colours to
    /// known paths. The sidecar is a BARE `ColorPalette` — no
    /// envelope, no format — and deliberately outside the
    /// migration census (#945 review): a breaking `ColorPalette`
    /// schema change must rule the sidecar deliberately
    /// (profiles-files.md's bump paragraph) — #1517's shelf keys are
    /// rewritten here, in memory, since the file never is.
    public func importPalette(from url: URL) throws -> ColorPalette {
        guard let data = try? Data(contentsOf: url),
            let raw = try? JSONDecoder().decode(
                ColorPalette.self,
                from: data
            )
        else {
            throw StoreError.invalidFile
        }
        let known = Set(ColorPaletteKeys.all)
        let colors = ConfigMigration.shelvedPaletteColors(raw.colors)
            .filter { known.contains($0.key) }
        return ColorPalette(name: raw.name, colors: colors)
    }

    private func write(_ palettes: [ColorPalette]) throws {
        keepCorrupt()
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [
            .prettyPrinted, .sortedKeys,
        ]
        let doc = PaletteDocument(
            format: PaletteDocument.currentFormat,
            palettes: palettes
        )
        // Atomic: a crash mid-flush must not truncate the library
        // — a corrupt file decodes to [] and the next save would
        // rewrite it with only the new palette, losing it all.
        try encoder.encode(doc).write(
            to: fileURL,
            options: .atomic
        )
    }

    /// The library a save starts from (#2324 ruling 13): a newer
    /// build's still refuses, while a corrupt one starts empty and
    /// `write` keeps its copy. A delete or rename reads through
    /// `libraryPalettes`, since a corrupt library holds nothing to name.
    private func writableLibrary() throws -> [ColorPalette] {
        do {
            return try libraryPalettes()
        } catch StoreError.unreadableLibrary
            where newerFormat() == nil
        {
            return []
        }
    }

    /// The library a newer build wrote, if it did (#2325) — the
    /// one pairing of this file with its format.
    public func newerFormat() -> NewerFormatOnDisk? {
        NewerFormatOnDisk.check(
            fileURL,
            .palettes,
            knows: PaletteDocument.currentFormat
        )
    }

    /// Keeps a corrupt library's copy before `write` replaces it;
    /// a newer one reaching here is a restore's, which discarded
    /// the file first, and is not corrupt.
    private func keepCorrupt() {
        guard newerFormat() == nil else { return }
        CorruptFile.keepBeforeOverwrite(
            fileURL,
            as: PaletteDocument.self,
            in: migrationBackups
        )
    }
}
