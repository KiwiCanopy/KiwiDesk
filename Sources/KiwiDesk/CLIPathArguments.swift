import Foundation
import KiwiDeskCore

/// The socket verbs whose path argument is a file the caller
/// names (#2517). The app's working directory is not the
/// caller's, so a relative path is resolved here, against the
/// shell's, before it is sent; Core refuses one that arrives
/// relative.
enum CLIPathArguments {
    /// Each verb and its path's place among the arguments that are
    /// no flag.
    static let verbs: [String: Int] = [
        KiwiCore.exportSetupCommand: 0,
        KiwiCore.restoreSetupCommand: 0,
        KiwiCore.exportLogCommand: 0,
        KiwiCore.setSyncFolderCommand: 0,
        KiwiCore.exportLookCommand: 1,
        KiwiCore.importLookCommand: 0,
        // Only `file` takes a third argument.
        KiwiCore.setLookWallpaperCommand: 2,
        KiwiCore.exportPaletteCommand: 1,
        KiwiCore.importPaletteCommand: 0,
    ]

    /// The flags those verbs know, wherever they stand.
    static let flags: Set<String> = [
        KiwiCore.includeInitLuaFlag,
        KiwiCore.initLuaFlag,
        KiwiCore.includeWallpaperFlag,
    ]

    /// `arguments` with the path made absolute against `directory`,
    /// for a verb that takes one.
    static func resolved(
        _ arguments: [String],
        command: String,
        directory: String = FileManager.default.currentDirectoryPath
    ) -> [String] {
        let named = arguments.indices.filter {
            !flags.contains(arguments[$0])
        }
        guard let place = verbs[command], named.indices.contains(place),
            // Empty is `set_sync_folder`'s "none", no path (#4370).
            !arguments[named[place]].isEmpty
        else { return arguments }
        let index = named[place]
        var resolved = arguments
        let path = (arguments[index] as NSString).expandingTildeInPath
        resolved[index] =
            path.hasPrefix("/")
            ? path
            : URL(fileURLWithPath: directory)
                .appendingPathComponent(path)
                .standardizedFileURL.path
        return resolved
    }
}
