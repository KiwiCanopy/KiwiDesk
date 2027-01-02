import Foundation
import Testing

/// A command argument that takes a table or a list reads it through
/// `JSONValue.objectValue` / `arrayValue`, so the CLI, the socket and
/// MCP reach it as JSON text (#3998). A `case .object` or
/// `case .array` match in Core outside the trees that read stored
/// files or Lua globals, which stay strict, is listed in `allowed`
/// with its reason. Trades: a match spelled without `case` (`==`,
/// `if let` on a helper) or qualified (`case JSONValue.object`) is
/// not seen, nor is any reader inside a skipped tree.
@Suite("JSON table decoder scan (#3998)", .tags(.census))
struct JSONTableDecoderScanTests {
    /// Trees whose readers decode stored or Lua-side values.
    private static let strict = ["Lua/", "Config/", "Appearance/"]

    /// Path under `Sources/KiwiDeskCore` → matches, each a reason.
    private static let allowed: [String: Int] = [
        // The type itself and its accessors.
        "IPC/JSONValue.swift": 3,
        "IPC/JSONValue+Tables.swift": 2,
        // Entries of a rect list the accessor already read.
        "Commands/KiwiCore+DisplayAreaCommands.swift": 2,
        // `float_rules`, `tile_rules`, `ignore_rules` Lua globals.
        "App/KiwiCore+Config.swift": 3,
        // The path's list, after the accessor normalised it.
        "Commands/SequenceKeyEdit.swift": 1,
        // Its own encoding, never an argument.
        "Tiling/AnimationSettings.swift": 1,
        // The live keep document, never an argument (#4538).
        "App/ChangedSettings.swift": 2,
        // The live and the stored keep document, as above (#4608).
        "Commands/KeepJudge+FollowingGaps.swift": 1,
    ]

    private static let pattern = try! NSRegularExpression(
        pattern: #"\bcase\s+(?:let\s+|var\s+)?\.(?:object|array)\b"#
    )

    @Test("a table argument reads through objectValue or arrayValue")
    func decodersUseTheAccessors() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        let paths = try SourceScan.censusPaths(under: root)
        #expect(paths.count > 100)
        var found: [String: Int] = [:]
        let scanned = paths.filter { path in
            !Self.strict.contains(where: path.hasPrefix)
        }
        for path in scanned {
            let source = try SourceScan.strippedSource(
                at: root.appendingPathComponent(path)
            )
            let hits = Self.pattern.numberOfMatches(
                in: source,
                range: NSRange(source.startIndex..., in: source)
            )
            if hits > 0 { found[path] = hits }
        }
        #expect(found == Self.allowed)
    }
}
