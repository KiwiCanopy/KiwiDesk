import Foundation
import Testing

/// `LiquidGlassGate.override` is process-global and every suite
/// running in parallel reads it, so a test may only pin it off,
/// clear it, or hand back what it found; any other answer goes
/// through the task-local `LiquidGlassGate.pinning` (the 6.2.0
/// release run's race, #3898). Off-main: a source scan.
@Suite("Glass gate pins")
struct GlassGatePinTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    /// Every assignment of the global under `Tests/`, with what it
    /// is set to.
    private static func assignments() throws -> [(String, String)] {
        let pattern =
            #"LiquidGlassGate\s*\.\s*override\s*=(?!=)\s*"#
            + #"(\{[^}]*\}|[^\s;)}]+)"#
        let regex = try NSRegularExpression(pattern: pattern)
        var found: [(String, String)] = []
        let tests = root.appendingPathComponent("Tests")
        for file in try SourceScan.swiftSources(under: tests) {
            let source = try SourceScan.strippedSource(at: file)
            let range = NSRange(source.startIndex..., in: source)
            for match in regex.matches(in: source, range: range) {
                guard let value = Range(match.range(at: 1), in: source)
                else { continue }
                let rhs = String(source[value])
                guard isAllowed(rhs, in: source) else {
                    found.append((file.lastPathComponent, rhs))
                    continue
                }
                found.append(("", rhs))
            }
        }
        return found
    }

    /// nil, a false closure, or a name the same file captured
    /// from the global itself.
    private static func isAllowed(_ rhs: String, in source: String)
        -> Bool
    {
        let squeezed = rhs.filter { !$0.isWhitespace }
        if squeezed == "nil" || squeezed == "{false}" { return true }
        guard squeezed.allSatisfy({ $0.isLetter || $0.isNumber })
        else { return false }
        return source.contains("let \(squeezed) = LiquidGlassGate.override")
    }

    @Test("a test pins the global gate off or clears it, nothing else")
    func globalPinsOnlyOff() throws {
        let all = try Self.assignments()
        // Non-vacuity: the Core fixtures pin it off by the dozen.
        #expect(all.count >= 50, "\(all.count) assignments seen")
        for (file, rhs) in all where !file.isEmpty {
            Issue.record(
                Comment(
                    rawValue:
                        "\(file) pins the global gate to \(rhs); pin "
                        + "through LiquidGlassGate.pinning instead"
                )
            )
        }
    }
}
