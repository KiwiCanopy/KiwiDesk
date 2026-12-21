import Foundation
import Testing

/// Every reader of a config FILE routes its bytes through
/// `ConfigMigration.migrated` before decoding, and the walk that
/// migration performs may only reach keys it was scoped to.
///
/// Both halves exist because both already failed. The crossing
/// shipped wired to `ProfileManager.read` alone, while
/// `SetupBundle` carries `[Profile]` inline and is the second
/// reader of the same file shape — so a backup written by the
/// build the migration exists to rescue was refused as "not a
/// KiwiDesk backup", permanently, since a backup is never
/// rewritten. A hand-listed census in prose is what missed it,
/// and prose is what this replaces (architect review,
/// 2026-08-20): the next reader arrives before its test does.
///
/// It lives in the GUI test target purely because `SourceScan`
/// does; it scans `Sources/KiwiDeskCore`.
///
/// Known limit: the `fileShapes` needle and a `readers` entry
/// guard each other, but their JOINT absence — a new shape the
/// scan was never told about — is invisible, the scan-level
/// twin of profiles-files.md's never-joined-store class (#945
/// prover).
@Suite("Config migration routing", .tags(.census))
struct ConfigMigrationRoutingTests {
    private var coreRoot: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
    }

    /// The top-level shapes a config FILE decodes into. Nested
    /// `container.decode` calls inside an `init(from:)` are not
    /// file readers and are not the subject here.
    private let fileShapes = [
        "Profile.self", "SetupBundle.self", "GuiConfig.self",
        "PaletteDocument.self", "LookDocument.self",
    ]

    /// Every file that decodes one of those shapes, and whether
    /// it must route. `true` = must name
    /// `ConfigMigration.migrated`, or the rewriting door
    /// `MigrationBackup.migrateInPlace`
    /// (`MigrationRewriteRoutingTests`); `false` = exempt, with
    /// the reason recorded beside it. **This map is the
    /// census** — the rule files point here rather than
    /// restating it.
    private let readers: [String: Bool] = [
        "Profiles/ProfileManager.swift": true,
        // The one-time settle's crossing check (#1530) decodes a
        // file to learn it IS a profile, migrating in memory only:
        // `read` would stamp the file it asks about.
        "Profiles/ProfileManager+Settle.swift": true,
        // A bundle carries `[Profile]` inline, so it reads the
        // same shape from a file this app wrote earlier.
        "App/KiwiCore+Backup.swift": true,
        // Routes through ConfigMigration so older sidecars are
        // migrated before decoding and repaired in place (#902).
        "Config/GuiConfigStore.swift": true,
        // Routes through ConfigMigration so legacy bare-array
        // palettes are migrated to wrapped format (#939). The
        // same file's export/import SIDECAR (a bare
        // `ColorPalette`, no envelope, no marker) is
        // deliberately OUTSIDE the census: `ColorPalette.self`
        // is not a file shape here, routing a markerless root
        // would misroute, and the ruling — a breaking
        // ColorPalette schema change must rule the sidecar
        // deliberately — lives in profiles-files.md's bump paragraph
        // (#945 review).
        "Appearance/PaletteStore.swift": true,
        "Appearance/LookStore.swift": true,
    ]

    @Test("Every config-file reader routes through the migration")
    func readersRouteThroughMigration() throws {
        let root = coreRoot
        let prefix = root.path + "/"
        var found: [String: Bool] = [:]
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            guard source.contains("decode("),
                fileShapes.contains(where: source.contains)
            else { continue }
            let key =
                file.path.hasPrefix(prefix)
                ? String(file.path.dropFirst(prefix.count))
                : file.path
            // A rewriting store migrates through the #1880 door,
            // which calls the migration for it.
            found[key] =
                source.contains("ConfigMigration.migrated")
                || source.contains("MigrationBackup.migrateInPlace(")
        }
        for (file, routes) in found.sorted(by: { $0.key < $1.key }) {
            let unlisted =
                "\(file) decodes a config file shape but is not "
                + "in the census; route it through "
                + "ConfigMigration.migrated, or list it exempt "
                + "with the reason"
            #expect(
                readers[file] != nil,
                Comment(rawValue: unlisted)
            )
            #expect(
                readers[file] == routes,
                Comment(
                    rawValue:
                        "\(file) routes=\(routes) but the census "
                        + "says \(readers[file] ?? false)"
                )
            )
        }
        // The inverse: a census entry whose reader vanished is
        // unfalsifiable, and a mistyped root would otherwise pass
        // this suite vacuously.
        for (file, _) in readers {
            #expect(
                found[file] != nil,
                Comment(
                    rawValue:
                        "\(file) no longer decodes a config file "
                        + "shape — drop its census entry"
                )
            )
        }
    }

    /// `scroll_duration` is an animation key and nothing else,
    /// and `scroll_speed` is a key nowhere at all.
    ///
    /// The #1020 walk rewrites by KEY at any depth and
    /// `readBackup` runs it across a whole `SetupBundle`, so a
    /// second `scroll_speed` JSON key anywhere in the config
    /// would put a value the walk was never scoped to inside its
    /// reach. The retired half matters just as much as the live
    /// one — re-declaring `scroll_speed` as a *different*
    /// setting's key would have this migration silently rename
    /// that setting instead.
    @Test("The scroll-duration rename stays scoped to one key")
    func scrollDurationKeyStaysUnique() throws {
        let root = coreRoot
        let prefix = root.path + "/"
        // The live key. Two entries, and they are different
        // kinds: the first is the CodingKey the walk must land
        // on, the second is the migration's own rename TARGET,
        // which is not a key declaration and cannot be reached by
        // the walk. A third entry of the first kind is the defect
        // this guards.
        // Since #3237 the key is the app-wide group's: gui.json
        // never stored `scroll_speed`, so the walk never reaches it,
        // and the pace crossing reads it from the profiles.
        let allowedLive: Set<String> = [
            "Config/AppWideSettings+Groups.swift",
            "Config/ConfigMigration+AnimationPace.swift",
            "Config/ConfigMigration+ScrollDuration.swift",
        ]
        // The retired key: only the migration that retires it may
        // still name it, and only as its own retired-key
        // constant.
        let allowedRetired: Set<String> = [
            "Config/ConfigMigration+ScrollDuration.swift"
        ]
        var live: Set<String> = []
        var retired: Set<String> = []
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let key =
                file.path.hasPrefix(prefix)
                ? String(file.path.dropFirst(prefix.count))
                : file.path
            if source.contains("\"scroll_duration\"") {
                live.insert(key)
            }
            if source.contains("\"scroll_speed\"") {
                retired.insert(key)
            }
        }
        // Assert the scan found its subject before asserting
        // anything about it: a needle that matches nothing passes
        // for having found no violations rather than for there
        // being none (rule-authoring.md).
        #expect(!live.isEmpty)
        #expect(
            live == allowedLive,
            Comment(
                rawValue:
                    "`scroll_duration` declarations: "
                    + "\(live.sorted()) — a second one owes "
                    + "ConfigMigration's walk a path, or this map "
                    + "a narrower home"
            )
        )
        #expect(
            retired == allowedRetired,
            Comment(
                rawValue:
                    "`scroll_speed` still named in: "
                    + "\(retired.sorted()) — the key is retired; "
                    + "only the migration may name it"
            )
        )
    }

    /// The retired `resize.feedback` drop stays scoped to one
    /// group and one key.
    ///
    /// This walk is narrower than #1020's — it drops `feedback`
    /// only under a parent named `resize` — but a scope has two
    /// halves and both can widen. A SECOND `resize` group
    /// anywhere in the config would hand the walk a parent it
    /// was never told about, and a second `"feedback"` key
    /// declared inside the existing one would be eaten silently.
    @Test("The refusal-sound drop stays scoped to one group")
    func refusalFeedbackDropStaysScoped() throws {
        let root = coreRoot
        let prefix = root.path + "/"
        // The group the walk lands on: one CodingKey
        // declaration, plus the migration's own literal, which
        // is the parent it matches rather than a key of its own.
        let allowedGroup: Set<String> = [
            "Tiling/TilingSettings+Coding.swift",
            "Config/ConfigMigration+RefusalSound.swift",
        ]
        // The retired key: only the migration retiring it may
        // still name it, and only as its retired-key constant.
        let allowedRetired: Set<String> = [
            "Config/ConfigMigration+RefusalSound.swift"
        ]
        var group: Set<String> = []
        var retired: Set<String> = []
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let key =
                file.path.hasPrefix(prefix)
                ? String(file.path.dropFirst(prefix.count))
                : file.path
            // A CodingKey named `resize` — the JSON group the
            // walk lands on. Unrelated enums spell the same
            // case, so the file has to be a coding one, and the
            // boundary keeps `resizeEcho` out.
            let declares =
                source.range(
                    of: "case resize(?![A-Za-z0-9_])",
                    options: .regularExpression
                ) != nil && source.contains("CodingKey")
            if declares || source.contains("key == \"resize\"") {
                group.insert(key)
            }
            if source.contains("\"feedback\"") {
                retired.insert(key)
            }
        }
        #expect(!group.isEmpty)
        #expect(
            group == allowedGroup,
            Comment(
                rawValue:
                    "`resize` groups: \(group.sorted()) — a "
                    + "second one is a parent the drop was never "
                    + "scoped to, or this map owes it an entry"
            )
        )
        #expect(
            retired == allowedRetired,
            Comment(
                rawValue:
                    "`feedback` still named in: "
                    + "\(retired.sorted()) — the key is retired; "
                    + "only the migration may name it"
            )
        )
    }

    /// The retired `app_bar.content` drop stays scoped to the App
    /// Bar groups, and `content` stays a key nothing declares.
    ///
    /// The walk drops `content` under any parent named `app_bar`,
    /// at any depth — the global bar and each layout's override
    /// (#1528). A scope has two halves and both can widen: a new
    /// `app_bar` group anywhere hands the drop a parent it was
    /// never told about, and a `content` CodingKey declared
    /// again would be a live value an older file's crossing
    /// drops. The declaration needle is deliberately broad —
    /// `case content` anywhere — so it fails CLOSED on a new one,
    /// which then has to state which kind it is.
    @Test("The App Bar content drop stays scoped to its groups")
    func appBarContentDropStaysScoped() throws {
        let root = coreRoot
        let prefix = root.path + "/"
        // The groups the walk lands on: the global bar, and the
        // two layouts that carry an override.
        let allowedGroup: Set<String> = [
            "Tiling/TilingSettings+Coding.swift",
            "Layouts/MonocleParams.swift",
            "Layouts/LayoutParams.swift",
        ]
        let allowedDeclaring: Set<String> = []
        var group: Set<String> = []
        var declaring: Set<String> = []
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let key =
                file.path.hasPrefix(prefix)
                ? String(file.path.dropFirst(prefix.count))
                : file.path
            if source.contains("= \"app_bar\""),
                source.contains("CodingKey")
            {
                group.insert(key)
            }
            if source.range(
                of: "case content(?![A-Za-z0-9_])",
                options: .regularExpression
            ) != nil {
                declaring.insert(key)
            }
        }
        #expect(!group.isEmpty)
        #expect(
            group == allowedGroup,
            Comment(
                rawValue:
                    "`app_bar` groups: \(group.sorted()) — a new "
                    + "one is a parent the drop was never scoped "
                    + "to, or this map owes it an entry"
            )
        )
        #expect(
            declaring == allowedDeclaring,
            Comment(
                rawValue:
                    "`content` declarations: "
                    + "\(declaring.sorted()) — a new CodingKey "
                    + "is a value the #1528 drop reaches; a "
                    + "non-key case needs its entry and reason"
            )
        )
    }
}
