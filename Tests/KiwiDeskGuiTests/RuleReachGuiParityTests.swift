import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Every rule-reach family reaches the Settings draft's own sites
/// (#453's review): `RuleReachFamilyParityTests` holds the Core
/// third, this the GUI's. The families are found by reflection over
/// `RuleReachSnapshot`, so a new one reds here until the encode,
/// the loaded page's resolve, the sidecar swap, the rule-half adopt
/// and drop, and the encode memo's key all name its draft field.
/// Each omission fails silently and differently: a stale memo, a
/// page showing the base, a profile's value baked into gui.json, a
/// failed write carrying the draft's half. Reach is a needle per
/// site; `LayoutCycleModelTests` and its siblings hold behaviour.
@Suite("Rule reach GUI parity")
@MainActor
struct RuleReachGuiParityTests {
    /// Each family → the `GuiConfig` field the draft edits it in.
    private static let draftField: [String: String] = [
        "appRules": "appRules",
        "titledAppRules": "titledAppRules",
        "floatRules": "floatRules",
        "keyLayers": "layers",
        "scrollGestures": "scrollGesture",
        "gestures": "gesture",
        "spaceHistory": "spaceHistory",
        "modeCycle": "modeCycle",
        "focusWrap": "focusWrap",
        "tileRules": "tileRules",
        "floatAutomatically": "floatAutomatically",
        // Both tiling-off families live in the profile's toggle
        // group, so its needles cannot tell them apart; the
        // encode's `snapshot.` needle below can (#3089).
        "tilingStart": "settings.tiling",
        "tilingOffHides": "settings.tiling",
    ]

    /// The memo key's field where a family's draft field is a path
    /// no `let` can spell.
    private static let memoField: [String: String] = [
        "tilingStart": "tilingStart",
        "tilingOffHides": "tilingOffHides",
    ]

    /// Sites a family skips by design, with the reason.
    private static let skips: [String: Set<String>] = [
        // A stored page's shortcut diff is the tiling write's
        // (`adoptRuleHalf`'s own comment), never adopted here.
        "adoptRuleHalf": ["layers"],
        // The page goes in as a draft of rows (`keyPageDraft`, #4312).
        "encodeReach": ["layers"],
    ]

    private func families() throws -> [String] {
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        let snapshot = try #require(core.ruleReachSnapshot())
        return Mirror(reflecting: snapshot).children.compactMap {
            child in
            let type = String(describing: type(of: child.value))
            // The shortcuts' table is one of rows (#4312).
            return type.hasPrefix("RuleReachTable") || type == "KeyRowTable"
                ? child.label : nil
        }
    }

    private func source(_ file: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
            .appendingPathComponent(file)
        return try SourceScan.strippedSource(at: url)
    }

    private func body(_ declaration: String, in file: String) throws
        -> String
    {
        let text = try source(file)
        let found = SourceScan.declarationBody(after: declaration, in: text)
        return try #require(found, "\(declaration) not found in \(file)")
    }

    @Test("every family is mapped, and found")
    func everyFamilyIsMapped() throws {
        let found = try families()
        #expect(found.count >= 6, "reflection found \(found)")
        #expect(Set(found) == Set(Self.draftField.keys))
    }

    @Test("each draft site names every family's field")
    func everySiteNamesEveryFamily() throws {
        let reach = "SettingsModel+RuleReach.swift"
        let half = "SettingsModel+RuleHalf.swift"
        let sites: [(String, String, String, (String) -> String)] = [
            (
                "encodeReach", "func encodeReach()", reach,
                { "config.\($0)" }
            ),
            (
                "resolveLoadedRules", "func resolveLoadedRules(", reach,
                { "config.\($0) =" }
            ),
            (
                "sidecarConfig", "var sidecarConfig:", reach,
                { "sidecar.\($0) =" }
            ),
            (
                "adoptRuleHalf", "func adoptRuleHalf()", half,
                { "cleanConfig.\($0) = config.\($0)" }
            ),
            (
                // `restoreRuleHalf` and `restoreGlobals` share it.
                "copyRuleHalf", "func copyRuleHalf(", half,
                { "target.\($0) = source.\($0)" }
            ),
        ]
        let families = try families()
        #expect(!families.isEmpty)
        for (name, declaration, file, needle) in sites {
            let text = try body(declaration, in: file)
            for family in families {
                let field = try #require(Self.draftField[family])
                if Self.skips[name]?.contains(field) == true { continue }
                #expect(
                    text.contains(needle(field)),
                    "\(name) never names \(family) (\(needle(field)))"
                )
            }
        }
    }

    /// The two tiling-off families share a draft field, so the
    /// encode's own table writes are what tell them apart (#3089).
    @Test("the encode writes every family's table")
    func encodeWritesEveryFamily() throws {
        let text = try body(
            "func encodeReach()",
            in: "SettingsModel+RuleReach.swift"
        )
        for family in try families() {
            #expect(
                text.contains("snapshot.\(family) =")
                    || family == "keyLayers"
                        && text.contains("snapshot.encodeKeys("),
                "encodeReach never encodes \(family)"
            )
        }
    }

    /// A row's ↺ settles a family's reach through this table (#792),
    /// so a family it misses leaves its reach behind.
    @Test("the revert's family table names every family's field")
    func revertTableNamesEveryFamily() throws {
        // The whole file: the table is an array literal, and the
        // file holds nothing else that names a draft field.
        let text = try source("RuleFamilyField.swift")
        let families = try families()
        #expect(!families.isEmpty)
        for family in families {
            let field = try #require(Self.draftField[family])
            #expect(
                text.contains("\\.\(field)")
                    || text.contains(".\(field) == $1.\(field)"),
                "RuleFamilyField never names \(family) (\(field))"
            )
        }
    }

    /// The app rule families: the reach families the App Rules
    /// census names, so a new app rule store joins this guard by
    /// joining both (#3341).
    private func appRuleFamilies() throws -> [String] {
        let census = Set(AppRulesKey.allCases.map { "\($0)" })
        return try families().filter(census.contains)
    }

    /// Families a site skips by design, with the reason.
    private static let appSiteSkips: [String: Set<String>] = [
        // No keep root writes a Tile rule, so no keep reaches one.
        "takeKeptRules": ["tileRules"],
        // Only the Space and float stores draw a per-app reach row
        // (`reachDiffRows`); the rest revert with their row.
        "revertRuleReach": ["tileRules", "floatAutomatically"],
    ]

    @Test("a kept rule and a reach row's revert name each app family")
    func appRuleSitesNameEveryAppFamily() throws {
        let found = try appRuleFamilies()
        #expect(found.count >= 4, "app families found: \(found)")
        let sites: [(String, String, String, (String) -> String)] = [
            (
                "takeKeptRules", "static func takeKeptRules(",
                "SettingsModel+LiveWrite.swift", { "stored.\($0)." }
            ),
            (
                "revertRuleReach", "private func revertRuleReach(",
                "SettingsModel+RowRevert.swift",
                { "case .appRules(.\($0)):" }
            ),
        ]
        for (name, declaration, file, needle) in sites {
            for skip in Self.appSiteSkips[name] ?? [] {
                #expect(found.contains(skip), "stale skip: \(skip)")
            }
            let text = try body(declaration, in: file)
            for family in found {
                let skipped = Self.appSiteSkips[name]?.contains(family)
                #expect(
                    text.contains(needle(family)) != (skipped == true),
                    "\(name) and \(family): named or skipped, not both"
                )
            }
        }
    }

    @Test("the encode memo keys on every family's field")
    func memoKeysEveryFamily() throws {
        let cache = try body(
            "struct EncodedReachCache",
            in: "SettingsModel+LayerPass.swift"
        )
        let text = try #require(
            SourceScan.declarationBody(
                after: "struct Key: Equatable",
                in: cache
            )
        )
        for family in try families() {
            let field = try #require(
                Self.memoField[family] ?? Self.draftField[family]
            )
            #expect(
                text.contains("let \(field):"),
                "EncodedReachCache.Key misses \(family): a stale encode"
            )
        }
    }

    /// A key field fed a constant serves a stale encode as surely as
    /// a missing one, so the memo's one build names each draft field
    /// for its own. The tiling-off families read a toggle group and
    /// are the `Key` declaration's alone.
    @Test("the encode memo is fed every family's draft field")
    func memoIsFedEveryFamily() throws {
        let text = try body(
            "var encodedReach:",
            in: "SettingsModel+RuleReach.swift"
        )
        #expect(text.contains("EncodedReachCache.Key("))
        for family in try families() where Self.memoField[family] == nil {
            let field = try #require(Self.draftField[family])
            #expect(
                text.contains("\(field): config.\(field)"),
                "the memo key is not fed config.\(field)"
            )
        }
    }
}
