import Foundation
import Testing

/// Every applier of a profile's pins crosses its #3805 debt first
/// (profiles.md ▸ the frozen plan survives one release): each
/// `runtimePins(of:` call in Core hands it `crossOwedPlan(…)`, so an
/// owed profile is pinned before its pins reach the screens and the
/// debt ends in the file. A read (`arrangement(of:in:)`) crosses in
/// memory and writes nothing.
///
/// Fails OPEN for an applier that crosses into a local first and
/// hands the local on; such a site is review's.
@Suite("Plan crossing seam (#3805)")
struct PlanCrossingSeamTests {
    private static let call = "runtimePins(of:"
    private static let crossed = "runtimePins(of: crossOwedPlan("

    @Test("every applier of a profile's pins crosses its debt first")
    func appliersCross() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var calls = 0
        var crossings = 0
        var bare: [String] = []
        for file in try SourceScan.swiftSources(under: root) {
            let source = try SourceScan.strippedSource(at: file)
            let all =
                source.occurrences(of: Self.call)
                - source.occurrences(of: "func " + Self.call)
            let good = source.occurrences(of: Self.crossed)
            calls += all
            crossings += good
            if all != good { bare.append(file.lastPathComponent) }
        }
        #expect(calls > 0)
        #expect(
            bare.isEmpty,
            "applies pins without crossing: \(bare.sorted())"
        )
        #expect(crossings == calls)
    }

    @Test("the crossing writes through the pin-store door")
    func crossingEndsInTheDoor() throws {
        let file = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDeskCore/App/KiwiCore+ScreenArrangement.swift"
            )
        let source = try SourceScan.strippedSource(at: file)
        let body = try #require(
            source.range(of: "func crossOwedPlan(").map {
                String(source[$0.lowerBound...])
            }
        )
        let take = body.range(of: "crossed.takePins(")
        let write = body.range(of: "profiles.write(crossed)")
        #expect(take != nil)
        #expect(write != nil)
        if let take, let write {
            #expect(take.lowerBound < write.lowerBound)
        }
    }
}
