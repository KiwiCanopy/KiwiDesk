import Foundation
import Testing

/// Which files declare `SettingsTheme`'s tokens: the type's own file
/// and every `SettingsTheme+*.swift` beside it, so a token declared
/// in an extension cannot escape the completeness guards
/// (`SettingsThemeTokenTests`, `SettingsThemeWiringTests`).
enum SettingsThemeSource {
    static func files(from path: String) throws -> [URL] {
        let root = SourceScan.repoRoot(from: path)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
        let files = try SourceScan.censusSources(under: root)
            .filter { declares($0) }
        try #require(
            files.contains {
                $0.lastPathComponent == "SettingsTheme.swift"
            }
        )
        return files
    }

    static func declares(_ file: URL) -> Bool {
        let name = file.lastPathComponent
        return name == "SettingsTheme.swift"
            || name.hasPrefix("SettingsTheme+")
    }

    /// Their source joined, comments stripped.
    static func text(from path: String) throws -> String {
        try files(from: path)
            .map {
                SourceScan.stripComments(
                    try String(contentsOf: $0, encoding: .utf8)
                )
            }
            .joined(separator: "\n")
    }
}
