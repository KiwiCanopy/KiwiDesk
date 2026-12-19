import Foundation
import Testing

@testable import KiwiDesk

/// The retired system colours' lens, split from the token lists at
/// the §2.1 ceiling; it is still `SettingsThemeWiringTests`' own.
extension SettingsThemeWiringTests {
    /// A LENS, not a list (the #520 rule): it scans for the shape
    /// across the whole tree, so a file added next year is covered
    /// by existing. There is no exemption map on purpose — if one
    /// of these ever has a legitimate home, that is a design
    /// argument to have, not an entry to add quietly.
    @Test("no retired system colour survives in the tree")
    func retiredSystemColorsAreGone() throws {
        // `.accentColor` with the LEADING DOT, not
        // `Color.accentColor`: a guard-prover run put
        // `hovering ? .accentColor : SettingsTheme.hairline` into
        // a Home card, where the type is inferred from the other
        // arm — the live defect, rendering the hover ring in the
        // user's system accent — and the spelled-out needle
        // passed green. Every escape hatch (`.foregroundColor(`,
        // `.tint(`, a ternary arm) is an inferred position, so the
        // dot form is the one that watches the COLOUR rather than
        // one way of writing it, and it subsumes the qualified
        // spelling. `SettingsTheme.accent` does not contain it.
        //
        // `controlAccentColor` is the same colour by another
        // route and would otherwise be uncovered.
        let retired = [
            ".accentColor",
            ".controlAccentColor",
            ".controlBackgroundColor",
            ".separatorColor",
            // Retired by the dark pass: it follows the system
            // WINDOW background, which this window no longer
            // uses — the schematic kit's fallbacks were its
            // last two sites.
            ".textBackgroundColor",
        ]
        var offenders: [String] = []
        var scanned = 0
        for file in try chromeSources() {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            scanned += 1
            for needle in retired where source.contains(needle) {
                offenders.append(
                    "\(needle) in \(file.lastPathComponent)"
                )
            }
        }
        // A scan over no files would pass having read nothing
        // (#635).
        #expect(scanned > 50)
        #expect(
            offenders.isEmpty,
            Comment(
                rawValue:
                    "retired system colours: "
                    + offenders.joined(separator: ", ")
                    + " — these do not follow SettingsTheme "
                    + "(and Color.accentColor does not follow "
                    + "`.tint` either). Use the token."
            )
        )
    }

    /// `token(light:dark:)` is open to the theme's own extension
    /// files, so this holds what `private` held: no other file mints
    /// a colour from hexes (#3937). It reads two spellings, the
    /// qualified call and a declaration; a call through an alias of
    /// the type is review's.
    @Test("only the theme's files construct a token")
    func tokensAreMintedInTheTheme() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        let call = /SettingsTheme\s*\.\s*token\s*\(|=\s*token\s*\(/
        let minting = try SourceScan.censusSources(under: root).filter {
            try SourceScan.blankedSource(at: $0).contains(call)
        }
        let outside = minting.filter { !SettingsThemeSource.declares($0) }
        // The theme's own file mints, or the needle went blind.
        #expect(minting.count > outside.count)
        #expect(
            outside.isEmpty,
            "tokens minted in \(outside.map(\.lastPathComponent))"
        )
    }
}
