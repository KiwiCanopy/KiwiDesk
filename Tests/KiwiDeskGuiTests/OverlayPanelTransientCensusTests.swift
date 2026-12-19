import Foundation
import Testing

/// Every overlay panel Core builds keeps `.transient`, so Mission
/// Control's overview leaves it out (borders.md ▸ "The ring draws
/// on the `.transient` panel", #1917; the drag ghost, #3995). The
/// subject is the panel's collection behaviour, reached three
/// ways: a file building a panel (`SomePanel(contentRect:`) sets
/// its behaviour there or through `BarPanel.configure`; an
/// assignment to `collectionBehavior` takes a `[…]` literal
/// holding `.transient` or copies another panel's, any other
/// right-hand side failing closed; and a removing call takes a
/// `.member` or `[…]` literal without `.transient` (an
/// intersection, with it), any other argument failing closed.
/// The trade: the build clause reads by file, so a second panel
/// in a file that sets one is not seen, and a copy is trusted,
/// its source being a literal read here.
@Suite(
    "Overlay panels stay out of Mission Control (#3995)",
    .tags(.census)
)
struct OverlayPanelTransientCensusTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    /// File name → why its behaviour may lack `.transient`.
    private static let allowed: [String: String] = [:]

    /// Mutating set operations that can drop a member.
    private static let removers = [
        "remove", "subtract", "formIntersection",
        "formSymmetricDifference",
    ]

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
                sites.append(Site(file: file, rhs: balanced(rest)))
            }
        }
        return sites
    }

    /// `rest` up to its first bracket's balanced close when it
    /// opens with `open`, else up to the line's end.
    private func balanced(
        _ rest: Substring,
        _ open: Character = "[",
        _ close: Character = "]"
    ) -> String {
        guard rest.first == open else {
            return String(rest.prefix { $0 != "\n" })
        }
        var depth = 0
        for index in rest.indices {
            if rest[index] == open { depth += 1 }
            if rest[index] == close { depth -= 1 }
            if depth == 0 { return String(rest[...index]) }
        }
        return String(rest)
    }

    @Test("every assigned behaviour keeps .transient")
    func everyAssignmentKeepsTransient() throws {
        let sites = assignments(in: try sources())
        #expect(
            sites.contains {
                $0.file == "DragOverlay.swift" && $0.rhs.hasPrefix("[")
            }
        )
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

    @Test("every file building a panel sets its behaviour")
    func everyBuildSetsBehaviour() throws {
        let build = #/\b[A-Z]\w*\(\s*contentRect:/#
        let builders = try sources().filter { $0.1.contains(build) }
        #expect(builders.contains { $0.0 == "DragOverlay.swift" })
        let unset = builders.filter {
            !$0.1.contains(#/collectionBehavior\s*=(?!=)/#)
                && !$0.1.contains("BarPanel.configure(")
        }.map(\.0)
        #expect(unset.isEmpty, "\(unset)")
    }

    @Test("no panel removes .transient")
    func noRemoval() throws {
        let call = try Regex(
            #"collectionBehavior\s*\.\s*(?:"#
                + Self.removers.joined(separator: "|")
                + #")\s*(?=\()"#
        )
        var calls: [(String, String, Bool)] = []
        for (file, text) in try sources() {
            for hit in text.matches(of: call) {
                let rest = text[hit.range.upperBound...]
                let args = balanced(rest, "(", ")")
                calls.append(
                    (
                        file, String(args.dropFirst().dropLast()),
                        text[hit.range].contains("formIntersection")
                    )
                )
            }
        }
        #expect(
            calls.contains {
                $0.0 == "OverflowMarkOverlay.swift"
                    && $0.1.contains(".canJoinAllSpaces")
            }
        )
        let member = #/^\s*(?:\.\w+|\[[^\]]*\])\s*$/#
        // An intersection keeps only what it names, so it must name
        // `.transient`; every other remover must not.
        let offenders = calls.filter {
            $0.2 != $0.1.contains(".transient")
                || $0.1.wholeMatch(of: member) == nil
        }
        #expect(offenders.isEmpty, "\(offenders)")
    }
}
