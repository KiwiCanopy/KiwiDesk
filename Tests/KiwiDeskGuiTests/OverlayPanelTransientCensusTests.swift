import Foundation
import Testing

/// Every overlay panel Core builds keeps `.transient`, so Mission
/// Control's overview leaves it out (borders.md ▸ "The ring draws
/// on the `.transient` panel", #1917; the drag ghost, #3995). The
/// subject is the panel's collection behaviour; the spellings
/// reaching it are an assignment to `collectionBehavior` and a
/// removal from it. An assignment takes a `[…]` literal holding
/// `.transient`, or copies another panel's `collectionBehavior`;
/// any other right-hand side reds, so a set built elsewhere fails
/// closed. A removal of `.transient` reds. The trade: a panel
/// that never assigns its behaviour is not seen, and the shelf's
/// panels are held through `BarPanel.configure`'s one literal.
@Suite(
    "Overlay panels stay out of Mission Control (#3995)",
    .tags(.census)
)
struct OverlayPanelTransientCensusTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    /// File name → why its behaviour may lack `.transient`.
    private static let allowed: [String: String] = [:]

    private struct Site {
        let file: String
        let rhs: String
    }

    private func sources() throws -> [(String, String)] {
        try SourceScan.censusSources(
            under: Self.root.appendingPathComponent(
                "Sources/KiwiDeskCore"
            )
        ).map {
            ($0.lastPathComponent, try SourceScan.blankedSource(at: $0))
        }
    }

    /// Every `collectionBehavior = …` right-hand side: the balanced
    /// `[…]` literal, or the expression up to the line's end.
    private func assignments(in files: [(String, String)]) -> [Site] {
        let regex = #/collectionBehavior\s*=(?!=)\s*/#
        var sites: [Site] = []
        for (file, text) in files {
            for hit in text.matches(of: regex) {
                let rest = text[hit.range.upperBound...]
                sites.append(Site(file: file, rhs: rhs(of: rest)))
            }
        }
        return sites
    }

    private func rhs(of rest: Substring) -> String {
        guard rest.first == "[" else {
            return String(rest.prefix { $0 != "\n" })
        }
        var depth = 0
        for index in rest.indices {
            if rest[index] == "[" { depth += 1 }
            if rest[index] == "]" { depth -= 1 }
            if depth == 0 { return String(rest[...index]) }
        }
        return String(rest)
    }

    @Test("every assigned behaviour keeps .transient")
    func everyAssignmentKeepsTransient() throws {
        let files = try sources()
        #expect(!files.isEmpty)
        let sites = assignments(in: files)
        #expect(sites.contains { $0.rhs.hasPrefix("[") })
        let copy = #/^\w+\??\.collectionBehavior\s*$/#
        let offenders = sites.filter {
            if Self.allowed[$0.file] != nil { return false }
            if $0.rhs.hasPrefix("[") {
                return !$0.rhs.contains(".transient")
            }
            return $0.rhs.wholeMatch(of: copy) == nil
        }
        #expect(
            offenders.isEmpty,
            "\(offenders.map { "\($0.file): \($0.rhs)" })"
        )
        for (file, why) in Self.allowed {
            #expect(
                sites.contains {
                    $0.file == file && !$0.rhs.contains(".transient")
                },
                "stale allowance \(file): \(why)"
            )
        }
    }

    @Test("no panel removes .transient")
    func noRemoval() throws {
        let files = try sources()
        #expect(!files.isEmpty)
        let verbs = [
            "remove", "subtract", "subtracting",
            "formSymmetricDifference", "symmetricDifference",
        ]
        let removal = try Regex(
            #"collectionBehavior\s*\.\s*(?:"#
                + verbs.joined(separator: "|")
                + #")\s*\([^)]*\btransient\b"#
        )
        let offenders = files.filter {
            $0.1.contains(removal)
        }.map(\.0)
        #expect(offenders.isEmpty, "\(offenders)")
    }
}
