import Foundation
import Testing

@testable import KiwiDesk

/// Which ink the Update and New Screen Setup windows' text takes
/// (#3734): a `SettingsTheme` ink named on each `Text`, never a
/// hierarchical style, which resolves against whatever an ancestor
/// set. A card that resolves the hierarchical styles to its own
/// inks is the one container allowed a two-layer style, and it
/// holds no native control (gui.md).
///
/// Scans the comment- and literal-blanked sources of both windows'
/// folders. Trades a style reached through a helper or a view
/// defined outside them: `linkHover()`, which the cards resolve,
/// and the screen cards New Screen Setup composes from
/// `Settings/Components/Screens`, which review holds.
/// Off the main actor: one read of two folders.
@Suite("Update window inks (#3734)", .tags(.census))
struct UpdateWindowInkTests {
    private static let folders = [
        "Sources/KiwiDesk/Updates",
        "Sources/KiwiDesk/NewScreenSetup",
    ]

    /// File basename → how many two-layer `foregroundStyle` calls it
    /// holds: the notes card and the Highlights panel (#3650).
    private static let layered: [String: Int] = [
        "UpdateNotesGroups.swift": 2
    ]

    private static func sources() throws -> [(String, String)] {
        let root = SourceScan.repoRoot(from: #filePath)
        return try folders.flatMap { folder in
            try SourceScan.censusSources(
                under: root.appendingPathComponent(folder)
            )
            .map {
                ($0.lastPathComponent, try SourceScan.blankedSource(at: $0))
            }
        }
    }

    /// `.primary` … `.quaternary` as a style: after a delimiter, or
    /// on `Color` or a `…ShapeStyle` type, so `model.primary` does
    /// not count. Trades a style on any other qualifier (a typealias)
    /// and one passed through a variable named elsewhere.
    private static var hierarchical: Regex<Substring> {
        /(?:[\s(:?,\[!]|Color|ShapeStyle)\.(?:prim|second|terti|quatern)ary\b/
    }

    @Test("text names a SettingsTheme ink, never a hierarchical style")
    func textNamesAnInk() throws {
        let files = try Self.sources()
        #expect(files.count >= 25, "scanned \(files.count) files")
        let inked = files.filter { $0.1.contains("SettingsTheme.ink") }
        #expect(inked.count >= 8, "inked: \(inked.map(\.0))")
        let hits = files.filter { $0.1.contains(Self.hierarchical) }
            .map(\.0)
        #expect(hits.isEmpty, "hierarchical style in \(hits)")
    }

    /// A two-layer style hands its secondary layer to every native
    /// control beneath it: a checkbox's unchecked face drew dark
    /// grey under the window-wide one (#3734). The census is exact.
    @Test("only a card sets a two-layer foreground style")
    func layeredStylesAreCensused() throws {
        var found: [String: Int] = [:]
        for (name, text) in try Self.sources() {
            // One space per run, none before a paren: `return
            // foregroundStyle(` keeps its boundary, and `foregroundStyle
            // (` still meets the needle.
            let spaced = text.replacing(/\s+/, with: " ")
                .replacing(" (", with: "(")
            let count = Self.layeredCalls(in: spaced)
            if count > 0 { found[name] = count }
        }
        #expect(found == Self.layered, "two-layer styles: \(found)")
    }

    /// `foregroundStyle(` calls — dotted or implicit-self, at an
    /// identifier boundary — whose arguments split at depth 0.
    private static func layeredCalls(in text: String) -> Int {
        let needle = "foregroundStyle("
        var count = 0
        var rest = Substring(text)
        while let hit = rest.range(of: needle) {
            let before = rest[..<hit.lowerBound].last
            let bounded = !(before.map(Self.isIdentifier) ?? false)
            let tail = String(rest[hit.lowerBound...])
            if bounded,
                let args = SourceScan.callArguments(of: needle, in: tail),
                Self.splitsAtTopLevel(args)
            {
                count += 1
            }
            rest = rest[hit.upperBound...]
        }
        return count
    }

    private static func isIdentifier(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "_"
    }

    private static func splitsAtTopLevel(_ args: String) -> Bool {
        var inner = Substring(args)
        if inner.first == "(" && inner.last == ")" {
            inner = inner.dropFirst().dropLast()
        }
        var depth = 0
        for character in inner {
            switch character {
            case "(", "[", "{": depth += 1
            case ")", "]", "}": depth -= 1
            case "," where depth == 0: return true
            default: break
            }
        }
        return false
    }

    /// The census admits the cards because they hold no native
    /// control: every file that mounts one spells none. Trades a
    /// control inside a view the mounting file names but another
    /// file defines (`UpdateSpotlightRows`), which review holds.
    @Test("a card with a two-layer style holds no native control")
    func cardsHoldNoNativeControl() throws {
        let mounts = try Self.sources().filter {
            $0.1.contains(".updateNotesCard()")
                || $0.1.contains("UpdateHighlightsPanel(")
        }
        #expect(mounts.count >= 3, "mounts: \(mounts.map(\.0))")
        let controls = [
            "Toggle(", "Picker(", "UpdatePopUp(", "toggleStyle(",
            "TextField(", "Stepper(", "Slider(",
        ]
        for (name, text) in mounts {
            let found = controls.filter { text.contains($0) }
            #expect(found.isEmpty, "\(name) mounts a card over \(found)")
        }
    }

    /// A card's ground is fixed, so the card itself resolves
    /// `.primary` / `.secondary` to concrete inks: a link's
    /// `linkHover()` styles, and any text that drops its own ink.
    @Test(
        "a card resolves the hierarchical styles to its inks",
        arguments: ["func updateNotesCard", "struct UpdateHighlightsPanel"]
    )
    func cardResolvesTheInks(declaration: String) throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/Updates/UpdateNotesGroups.swift"
            )
        )
        let body = try #require(
            SourceScan.declarationBody(after: declaration, in: source),
            "\(declaration) is gone"
        )
        let squashed = body.split(whereSeparator: \.isWhitespace).joined()
        #expect(
            squashed.contains(
                ".foregroundStyle(SettingsTheme.ink,SettingsTheme.ink2)"
            ),
            "\(declaration) no longer hands its text the inks"
        )
    }
}
