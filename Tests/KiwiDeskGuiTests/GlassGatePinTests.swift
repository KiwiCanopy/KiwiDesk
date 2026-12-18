import Foundation
import Testing

/// `LiquidGlassGate.override` is read by every parallel suite, so
/// a test only pins it off; any other answer goes through the
/// task-local `LiquidGlassGate.pinning` (tests.md, process-global
/// state). The value must be a whole `{ false }` closure: a
/// conditional or a hand-back reds, and so does any test-side
/// extension, which could write it unqualified. Trade: the
/// qualified spelling is the needle, so a write through a
/// `LiquidGlassGate.self` alias is unseen. Off-main.
@Suite("Glass gate pins", .tags(.census))
struct GlassGatePinTests {
    private static let tests = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Tests")

    @Test("a test pins the global gate off, nothing else")
    func globalPinsOnlyOff() throws {
        let pattern =
            #"LiquidGlassGate\s*\.\s*override\s*=(?!=)\s*"#
            + #"(\{[^}]*\}|[^\s;)}]+)"#
        let regex = try NSRegularExpression(pattern: pattern)
        var seen = 0
        for file in try SourceScan.censusSources(under: Self.tests) {
            let source = try SourceScan.strippedSource(at: file)
            let range = NSRange(source.startIndex..., in: source)
            for match in regex.matches(in: source, range: range) {
                guard let value = Range(match.range(at: 1), in: source)
                else { continue }
                seen += 1
                let rhs = source[value].filter { !$0.isWhitespace }
                #expect(
                    rhs == "{false}",
                    Comment(
                        rawValue:
                            "\(file.lastPathComponent) pins the global "
                            + "gate to \(rhs); pin through "
                            + "LiquidGlassGate.pinning instead"
                    )
                )
            }
        }
        // Non-vacuity: the Core fixtures pin it off by the dozen.
        #expect(seen >= 50, "\(seen) writes seen")
    }

    @Test("no test extends the gate")
    func noTestSideExtension() throws {
        let regex = try NSRegularExpression(
            pattern: #"extension\s+(KiwiDeskCore\s*\.\s*)?LiquidGlassGate\b"#
        )
        for file in try SourceScan.censusSources(under: Self.tests) {
            let source = try SourceScan.strippedSource(at: file)
            let range = NSRange(source.startIndex..., in: source)
            #expect(
                regex.firstMatch(in: source, range: range) == nil,
                Comment(
                    rawValue:
                        "\(file.lastPathComponent) extends LiquidGlassGate"
                )
            )
        }
    }
}
