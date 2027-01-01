import Foundation
import Testing

@testable import KiwiDeskCore

/// Every rule-reach family reaches the three places a Save reads
/// it (#1655's architect review) and the one place a profile apply
/// resolves it: the families are the `RuleReachTable` properties
/// of `RuleReachSnapshot`, found by reflection, so a new one reds
/// here until `isEdited`, `saveRuleReach`, `overwriteProfile`'s
/// `writingRules: false` restore and `applyBehaviorOverrides` all
/// name it. Reach is a needle per site, not the encode — the
/// behaviour suites per family hold that.
@Suite("Rule reach family parity", .tags(.census))
@MainActor
struct RuleReachFamilyParityTests {
    /// Each family → its `Profile` fields, which a stored-profile
    /// Save keeps as stored and the apply helper resolves, or nil
    /// with the reason it does neither.
    private static let profileField: [String: [String]?] = [
        "appRules": ["appRules"],
        "titledAppRules": ["titledAppRules"],
        "floatRules": ["floatRules"],
        "scrollGestures": ["scrollGesture"],
        "gestures": ["gesture"],
        "spaceHistory": ["spaceHistory"],
        "modeCycle": ["modeCycle"],
        "focusWrap": ["focusWrap"],
        "tileRules": ["tileRules"],
        "floatAutomatically": ["floatAutomatically"],
        "tilingStart": ["settings.tiling.start"],
        "tilingOffHides": [
            "settings.tiling.offHidesBorders",
            "settings.tiling.offHidesBars",
        ],
        // The shortcut override is always the Save's own diff
        // (`overwriteProfile`'s docstring), never kept as stored,
        // and each apply caller registers it with its own VM.
        "keyLayers": nil,
    ]

    /// The one family told by row, which marks nothing touched: what
    /// moved is read off the files' answer (#4312).
    private static let keys = "keyLayers"

    /// Families the apply helper does not resolve → the resolver
    /// each Core reader calls instead. A profile's own value rides
    /// its `settings`, which the apply installs whole, and is read
    /// over the app-wide base where it is used (#3089).
    private static let resolvedAtRead: [String: [String]] = [
        "tilingStart": ["start(global:"],
        "tilingOffHides": ["offHidesBorders(base:", "offHidesBars(base:"],
    ]

    /// `text` with every whitespace run one space, so a needle
    /// survives a line wrapped at the column limit.
    private static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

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
            .appendingPathComponent("Sources/KiwiDeskCore/Profiles")
            .appendingPathComponent(file)
        return try SourceScan.strippedSource(at: url)
    }

    /// The body of `WindowRuleOverrides.init(_ profile:)`.
    private func windowRuleOverridesInit() throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/App")
            .appendingPathComponent("KiwiCore+StructuredRules.swift")
        let text = try SourceScan.strippedSource(at: url)
        let start = try #require(
            text.range(of: "init(_ profile: Profile?) {")
        )
        let end = try #require(
            text.range(
                of: "\n    }\n",
                range: start.upperBound..<text.endIndex
            )
        )
        return String(text[start.upperBound..<end.lowerBound])
    }

    @Test("every family is mapped, and found")
    func everyFamilyIsMapped() throws {
        let found = try families()
        #expect(found.count >= 5, "reflection found \(found)")
        #expect(Set(found) == Set(Self.profileField.keys))
    }

    @Test("isEdited reads every family both ways")
    func isEditedReadsEveryFamily() throws {
        let text = try source("KiwiCore+RuleReach.swift")
        let start = try #require(
            text.range(of: "public var isEdited: Bool {")
        )
        let end = try #require(
            text.range(
                of: "\n    }\n",
                range: start.upperBound..<text.endIndex
            )
        )
        let body = String(text[start.upperBound..<end.lowerBound])
        #expect(body.contains("keyBaseMoved"))
        #expect(
            body.contains(
                "keyLayers.profiles.contains(where: keyOverrideMoved"
            )
        )
        for family in try families() where family != Self.keys {
            #expect(
                body.contains("\(family).baseTouched"),
                "\(family) base edit never marks the Save"
            )
            #expect(
                body.contains("\(family).touched"),
                "\(family) profile edit never marks the Save"
            )
        }
    }

    @Test("saveRuleReach writes every family")
    func saveWritesEveryFamily() throws {
        let body = try SourceScan.functionBody(
            of: "saveRuleReach",
            in: "KiwiCore+RuleReachSave.swift",
            under: "Profiles"
        )
        for family in try families() {
            #expect(
                body.contains("snapshot.\(family)"),
                "saveRuleReach never reads \(family)"
            )
        }
    }

    /// The one writer a Save and a copy share (#4448): a family it
    /// misses is saved from no page and follows in every copy.
    @Test("writeOwnValues writes every family but the shortcuts")
    func ownValuesWriteEveryFamily() throws {
        let body = try ["writeOwnValues", "writeTilingToggle"].map {
            try SourceScan.functionBody(
                of: $0,
                in: "RuleReachSnapshot+OwnValues.swift",
                under: "Profiles"
            )
        }.joined()
        for family in try families() where family != Self.keys {
            let fields = try #require(Self.profileField[family] ?? nil)
            for field in fields {
                let name = field.split(separator: ".").last ?? ""
                #expect(body.contains("\(name) ="), "no write of \(field)")
            }
        }
    }

    /// The per-profile verdict the save and the Starter's Save
    /// read (#3759).
    private func judge() throws -> String {
        try SourceScan.functionBody(
            of: "touch",
            in: "RuleReachSnapshot+ProfileWrite.swift",
            under: "Profiles"
        )
    }

    @Test("the per-profile verdict judges every family")
    func touchJudgesEveryFamily() throws {
        let body = try judge()
        for family in try families() {
            // A table's touched keys, a list family's override, or
            // what the shortcut file would answer.
            #expect(
                body.contains("hit(\(family))")
                    || family == Self.keys
                        && body.contains("keyOverrideMoved(name)")
                    || body.contains("\(family).floatRuleOverride("),
                "the save's verdict never judges \(family)"
            )
        }
    }

    @Test("the lens marks, no table family, are judged and written too")
    func lensReachIsWritten() throws {
        let save = try SourceScan.functionBody(
            of: "saveRuleReach",
            in: "KiwiCore+RuleReachSave.swift",
            under: "Profiles"
        )
        #expect(save.contains("snapshot.lensReach"))
        #expect(save.contains("snapshot.touch("))
        #expect(save.contains("profile.lensReach ="))
        #expect(try judge().contains("fileLensReach"))
        let text = try source("KiwiCore+RuleReach.swift")
        let start = try #require(
            text.range(of: "public var isEdited: Bool {")
        )
        let end = try #require(
            text.range(
                of: "\n    }\n",
                range: start.upperBound..<text.endIndex
            )
        )
        let isEdited = text[start.upperBound..<end.lowerBound]
        #expect(isEdited.contains("lensReach"))
        #expect(isEdited.contains("fileLensReach"))
    }

    /// The held re-judge is a public Core scope; any other caller
    /// would hold the lens on's judgement where no lens Save runs.
    /// `rename_lens` (#4362) is one: it writes the marks, then the
    /// lens's own name. `keep_settings` (#4461) is the other: it
    /// clears a deleted lens's marks, then writes the lens list.
    @Test("the listed lens writers alone hold the reach re-judge")
    func reachHoldHasListedCallers() throws {
        let sites = try SourceScan.identifierSites(
            of: "withLensReachHeld",
            under: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources")
        )
        #expect(
            sites.map(\.file.lastPathComponent).sorted() == [
                "KiwiCore+KeepAppWide.swift",
                "KiwiCore+VisionLensRename.swift",
                "KiwiCore+VisionReach.swift",
                "SettingsModel+RuleReachSave.swift",
            ]
        )
    }

    @Test("every family's override is applied through the one helper")
    func applyResolvesEveryFamily() throws {
        let helper = try SourceScan.functionBody(
            of: "applyBehaviorOverrides",
            in: "KiwiCore+StructuredRules.swift",
            under: "App"
        )
        // The window-rule families resolve through the one
        // `WindowRuleOverrides(profile)` reading, so its init joins
        // the helper's body — only while the helper calls it.
        #expect(helper.contains("WindowRuleOverrides(profile)"))
        let rules = try windowRuleOverridesInit()
        let body = helper + rules
        for family in try families() {
            guard Self.resolvedAtRead[family] == nil,
                let fields = Self.profileField[family] ?? nil
            else { continue }
            for field in fields {
                #expect(
                    body.contains("profile?.\(field)"),
                    "\(family) never resolves on a profile apply"
                )
            }
        }
    }

    @Test("a family resolved at the read calls its resolver there")
    func readResolversAreCalled() throws {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDeskCore/App/KiwiCore+TilingToggle.swift"
            )
        let text = try SourceScan.strippedSource(at: url)
            .filter { !$0.isWhitespace }
        let found = try families()
        for (family, needles) in Self.resolvedAtRead {
            #expect(found.contains(family), "\(family) is no family")
            for needle in needles {
                #expect(
                    text.contains(".\(needle)".filter { !$0.isWhitespace }),
                    "\(family) is never read through \(needle)"
                )
            }
        }
    }

    @Test("a stored-profile Save keeps every rule family as stored")
    func overwriteKeepsEveryFamily() throws {
        let body = try SourceScan.functionBody(
            of: "overwriteProfile",
            in: "KiwiCore+ProfileEdit.swift",
            under: "Profiles"
        )
        for family in try families() {
            guard let fields = Self.profileField[family] ?? nil else {
                continue
            }
            for field in fields {
                #expect(
                    Self.oneLine(body).contains(
                        "existing.\(field) = stored.\(field)"
                    ),
                    "\(family) is written twice on a stored Save"
                )
            }
        }
    }
}
