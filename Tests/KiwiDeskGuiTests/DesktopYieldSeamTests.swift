import Foundation
import Testing

/// The desktop yield's wirings no behaviour suite sees go missing,
/// since the live hand-over runs in no test (#3861, #3848).
@Suite("Desktop yield wiring (#3861)")
struct DesktopYieldSeamTests {
    private static let home = "KiwiCore+DesktopYield.swift"

    /// A caller of the seam itself leaves Finder's report followed.
    @Test("One door calls the focus seam")
    func seamHasOneCaller() throws {
        #expect(try files(spelling: "desktopYield.focus?(") == [Self.home: 1])
    }

    /// Without the landing a pick of Finder is dropped for the whole
    /// second, and macOS never reports it again.
    @Test("The live hand-over tells what it sent and that it landed")
    func handOverTellsTheEcho() throws {
        let body = try SourceScan.functionBody(
            of: "focusDesktop",
            in: Self.home,
            under: "Commands"
        )
        #expect(body.contains("self?.stampDesktopYield(pid)"))
        #expect(body.contains("self?.desktopTookKey()"))
    }

    private func files(spelling needle: String) throws -> [String: Int] {
        let core = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var found: [String: Int] = [:]
        for url in try SourceScan.swiftSources(under: core) {
            let source = try SourceScan.strippedSource(at: url)
            let hits = source.components(separatedBy: needle).count - 1
            if hits > 0 { found[url.lastPathComponent] = hits }
        }
        return found
    }
}
