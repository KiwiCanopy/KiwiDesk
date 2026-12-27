import Foundation
import Testing

@testable import KiwiDeskCore

/// The glass fill's scoping clause (#1369), split from
/// `ConfigMigrationRoutingTests` at the tests.md file ceiling:
/// the step lands on `settings` by PATH, so the one thing a
/// second declarer of that key could do is hand the fill a
/// parent it was never scoped to.
@Suite("Config migration routing — the glass fill", .tags(.census))
struct ConfigMigrationGlassRoutingTests {
    private var coreRoot: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
    }

    /// The glass fill (#1369), the track-limit lift (#1354) and
    /// the overlay glass fill (#1620/#1621, which reaches the path
    /// through #1369's `glassSettingsKey` rather than a literal of
    /// its own) land on a profile root's `settings` and a bundle
    /// root's `profiles[].settings` by PATH: one CodingKey declares
    /// `settings` as a top-level key, plus each step's own
    /// literal. A second CodingKey declarer is a parent no step
    /// was scoped to.
    @Test("The settings-path steps have one declarer")
    func glassFillStaysScoped() throws {
        let root = coreRoot
        let prefix = root.path + "/"
        let allowed: Set<String> = [
            "Profiles/Profile+CodingKeys.swift",
            "Config/ConfigMigration+GlassDefault.swift",
            "Config/ConfigMigration+TrackLimit.swift",
            "Config/ConfigMigration+KiwiShelf.swift",
            "Config/ConfigMigration+BarEdges.swift",
            "Config/ConfigMigration+NumberedSplits.swift",
            "Config/ConfigMigration+SlotsOntoCounts.swift",
            // The keep document's root (#1685), never a file.
            "Commands/KiwiCore+ChangeReport.swift",
            // `kiwivision.current`'s answer key (#2103), never a file.
            "App/KiwiCore+VisionCurrent.swift",
            // `clipboard.current`'s answer key and its reason (#4167),
            // never a file.
            "Commands/KiwiCore+ClipboardCommands.swift",
        ]
        var declarers: Set<String> = []
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let key =
                file.path.hasPrefix(prefix)
                ? String(file.path.dropFirst(prefix.count))
                : file.path
            let declares =
                source.range(
                    of: "case settings(?![A-Za-z0-9_])",
                    options: .regularExpression
                ) != nil && source.contains("CodingKey")
            if declares || source.contains("\"settings\"") {
                declarers.insert(key)
            }
        }
        #expect(
            declarers == allowed,
            Comment(
                rawValue:
                    "`settings` declared in: \(declarers.sorted()) "
                    + "— a second top-level `settings` is a parent "
                    + "the glass fill was never scoped to, or this "
                    + "map owes it an entry"
            )
        )
    }

    /// The track-limit lift (#1354) edits every `"limit": N` in
    /// the TEXT — one key, wherever it lands — while the walk
    /// beside it lifts only under `settings.track`. That is safe
    /// exactly while `limit` is a stored key of the track group
    /// and its override alone: a second CodingKey spelling it
    /// would send the edit past the walk, and the envelope's
    /// re-parse compare would then fall back to re-serializing
    /// the whole file — the Double drift the surgical path exists
    /// to avoid, silently, on every migration. The `override`
    /// switch arm and the API record name the key without
    /// declaring it.
    @Test("The track-limit lift's key has one declarer per shape")
    func trackLimitKeyStaysUnique() throws {
        let root = coreRoot
        let prefix = root.path + "/"
        let allowed: Set<String> = [
            "Layouts/TrackParams.swift",
            "Layouts/TrackOverride.swift",
            "Config/ConfigMigration+TrackLimit.swift",
            "Commands/KiwiCore+TrackCommands.swift",
            "Commands/Reference/APIRecords+Layouts.swift",
        ]
        var declarers: Set<String> = []
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let key =
                file.path.hasPrefix(prefix)
                ? String(file.path.dropFirst(prefix.count))
                : file.path
            let declares =
                source.range(
                    of: "case limit(?![A-Za-z0-9_])",
                    options: .regularExpression
                ) != nil && source.contains("CodingKey")
            if declares || source.contains("\"limit\"") {
                declarers.insert(key)
            }
        }
        #expect(!declarers.isEmpty)
        #expect(
            declarers == allowed,
            Comment(
                rawValue:
                    "`limit` declared or named in: "
                    + "\(declarers.sorted()) — a second stored "
                    + "`limit` key sends the lift's textual edit "
                    + "past its walk, or this map owes it an entry"
            )
        )
    }

    /// The reach step's edit matches by key as well (#4233).
    @Test("The sticky reach step's key has one declarer")
    func desktopReachKeyStaysUnique() throws {
        let root = coreRoot
        let prefix = root.path + "/"
        var namers: Set<String> = []
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            guard source.contains("\"desktop_reach\"") else { continue }
            namers.insert(
                file.path.hasPrefix(prefix)
                    ? String(file.path.dropFirst(prefix.count))
                    : file.path
            )
        }
        #expect(
            namers == [
                "Borders/StickyStyle.swift",
                "Commands/KiwiCore+StickyCommands.swift",
                "Config/ConfigMigration+DesktopReach.swift",
            ],
            Comment(
                rawValue: "`desktop_reach` named in: \(namers.sorted())"
            )
        )
    }
}
