import Foundation
import Testing

/// A glyph-only icon control rests as the bare glyph and shows its
/// chip on hover (#1393): one chip, `iconHoverChip`, reached by the
/// icon affordance, the `?` and both branches of the rule trash.
@Suite("Icon hover chip (#1393)", .tags(.census))
struct IconHoverChipTests {
    private func source(_ path: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
            .appendingPathComponent(path)
        return SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
    }

    private func body(of name: String, in source: String) -> String {
        guard let start = source.range(of: "func \(name)(") else {
            return ""
        }
        let rest = source[start.upperBound...]
        let end = rest.range(of: "\n    func ")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    @Test("the chip rests at nothing, and the icon affordance takes it")
    func chipRestsAtNothing() throws {
        let rows = try source("Components/Common/HoverAffordances.swift")
        let chip = body(of: "iconHoverChip", in: rows)
        // The rest and lift are theme tokens — which ones is a
        // tuning — and a glyph-only chip takes no edge: no passive
        // control shares its shape (#2047).
        let call = squashed(chip)
        #expect(call.contains(".hoverHighlight(rest:resting?SettingsTheme."))
        #expect(call.contains(":.clear,hover:SettingsTheme."))
        #expect(call.contains("edge:nil,"))
        #expect(!chip.contains(".opacity("))
        #expect(chip.contains("resting: Bool = false"))
        #expect(chip.contains("tint(SettingsTheme."))
        #expect(
            body(of: "iconButtonAffordance", in: rows).contains(
                "iconHoverChip("
            )
        )
    }

    /// The text button chip is the shared chip's default tier
    /// (#2047): its arguments name the rest, hover and edge
    /// tokens, and the chip paints exactly what it is handed —
    /// the fill switches between them and the edge strokes.
    @Test("the button chip tier names the tokens and the edge")
    func buttonTierNamesTokens() throws {
        let raw = try source("Components/Common/HoverAffordances.swift")
        let rows = squashed(raw)
        let tier = squashed(body(of: "hoverHighlight", in: raw))
        for needle in [
            "rest:Color=SettingsTheme.",
            "hover:Color=SettingsTheme.",
            "edge:Color?=SettingsTheme.",
            "rest:rest,hover:hover,edge:edge,",
        ] {
            #expect(tier.contains(needle), Comment(rawValue: needle))
        }
        for needle in [
            ".fill(hovering&&isEnabled?hover:rest)",
            ".strokeBorder(edge,lineWidth:1)",
        ] {
            #expect(rows.contains(needle), Comment(rawValue: needle))
        }
    }

    private func squashed(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined()
    }

    /// A full-row entry rests at nothing and lifts on a theme
    /// token rather than a bare opacity (#2047); which token is a
    /// tuning. A row whose click changes nothing holds flat.
    @Test("a full-row entry rests at nothing and lifts on a token")
    func rowLiftsOneRestStep() throws {
        let rows = try source("Components/Common/HoverAffordances.swift")
        let row = body(of: "rowHoverHighlight", in: rows)
        #expect(
            squashed(row).contains(
                "hoverHighlight(rest:.clear,hover:lifts?SettingsTheme."
            )
        )
        #expect(squashed(row).contains(":.clear,edge:nil,"))
        #expect(!row.contains(".opacity("))
    }

    @Test("the ? and both rule-trash branches take the one chip")
    func everyIconTakesIt() throws {
        let help = try source("Components/Common/HelpButton.swift")
        #expect(help.occurrences(of: ".iconHoverChip(") == 1)
        #expect(!help.contains(".hoverHighlight("))
        let trash = try source("Components/Common/AppRuleIdentity.swift")
        #expect(trash.occurrences(of: ".iconHoverChip()") == 1)
        // A menu's ink is its neutral label's, never the label view's.
        #expect(trash.occurrences(of: ".neutralIconMenuLabel()") == 1)
        #expect(trash.occurrences(of: ".iconButtonAffordance(") == 1)
    }

    /// A mark standing alone beside text keeps the rest fill; the
    /// register is the ruled sites (owner, 2026-09-25; the Lua button
    /// and a sequence's count, `ui-designer`, #4152), so a new one is
    /// a ruling rather than a default.
    @Test("only the standalone marks rest on a fill")
    func restingRegister() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        var hits: [String: Int] = [:]
        for url in try SourceScan.censusSources(under: root) {
            let text = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            let n = text.occurrences(of: "resting: true")
            if n > 0 { hits[url.lastPathComponent] = n }
        }
        #expect(
            hits == [
                "LuaEditButton.swift": 1,
                "ProfilesSection+Rename.swift": 1,
                "ProfilesSection+ScreenSetups.swift": 1,
                "SequenceActionsToggle.swift": 1,
            ]
        )
    }

    /// The add-setup trigger is the window's bordered action button
    /// opening a native menu, never a SwiftUI `Menu`, whose bordered
    /// bezel takes the tint — green while key, near-black under the
    /// neutral ink (#1393).
    @Test("the add-setup trigger is a bordered button, not a Menu")
    func addSetupIsAButton() throws {
        let setups = try source(
            "Components/Profiles/DesktopsGroup+Setups.swift"
        )
        let body = body(of: "addSetupMenu", in: setups)
        #expect(body.contains("NativePullDown("))
        #expect(!body.contains("Menu {"))
        let pullDown = try source("Components/Common/NativePullDown.swift")
        #expect(pullDown.contains(".settingsActionButton()"))
        #expect(pullDown.contains("menu.autoenablesItems = false"))
        #expect(pullDown.contains("entry.isEnabled = item.enabled"))
    }

    /// The wiring the behaviour tests cannot see (guard-prover,
    /// #1393): the affordance hands `resting` on, both trash sites
    /// take the one words ladder, and the checklist greys a follower.
    @Test("the affordance, trash words and follower grey are wired")
    func wiringIsWired() throws {
        let rows = try source("Components/Common/HoverAffordances.swift")
        #expect(
            body(of: "iconButtonAffordance", in: rows).contains(
                "resting: resting"
            )
        )
        for path in [
            "Components/Common/AppRuleIdentity.swift",
            "Components/Keybindings/Recorder/KeyRecorderField+Clear.swift",
        ] {
            #expect(
                try source(path).contains("RuleReachWords.removeEverywhere("),
                Comment(rawValue: path)
            )
        }
        let checklist = try source(
            "Components/AppRules/RuleReachChecklist.swift"
        )
        #expect(
            checklist.filter { !$0.isWhitespace }.contains(
                ".disabled(locked||follows||lacking||clashing"
                    + "||reading.extraKey)"
            )
        )
        // The view's `lacking` and `clashing` are the model's, not
        // constants (#2022, #3124).
        #expect(
            checklist.contains(
                "let lacking = reading.lacking.contains(profile)\n"
            )
        )
        #expect(
            checklist.contains(
                "let clashing = reading.clashing.contains(profile)\n"
            )
        )
    }
}
