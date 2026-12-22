import Foundation
import Testing

@testable import KiwiDesk

/// The census label's one reader of the English manifest.
@Suite("Census label reader", .tags(.census))
struct CensusLabelReaderTests {
    private static let root = SourceScan.repoRoot(
        from: #filePath
    )

    /// The census-label seam has ONE runtime reader of the
    /// English manifest: `SettingsCensusLabel`. A second
    /// `LocaleCatalog.load("en")` caller in the GUI would mint
    /// a second cached English copy that drifts from the first
    /// — `LocaleCatalog.load` went public for exactly one
    /// caller class, and this is the guard the rule names.
    @Test("the English manifest has one GUI reader")
    func manifestHasOneReader() throws {
        let root = Self.root.appendingPathComponent(
            "Sources/KiwiDesk"
        )
        var callers: [String] = []
        var scanned = 0
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            scanned += 1
            if source.contains("LocaleCatalog.load(") {
                callers.append(file.lastPathComponent)
            }
        }
        #expect(scanned > 50)
        #expect(callers == ["SettingsCensusLabel.swift"])
    }
}
