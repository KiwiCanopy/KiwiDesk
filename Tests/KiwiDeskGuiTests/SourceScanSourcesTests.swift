import Foundation
import Testing

/// The family's file enumeration (#4006): a root that is not a
/// directory throws, so a moved root reds every scan over it
/// rather than handing it an empty tree to pass on.
@Suite("SourceScan file enumeration (#4006)", .tags(.census))
struct SourceScanSourcesTests {
    private let root = SourceScan.repoRoot(from: #filePath)

    @Test("a missing root throws")
    func missingRootThrows() {
        let gone = root.appendingPathComponent("Sources/NoSuchTarget")
        #expect(throws: SourceScan.MissingRoot.self) {
            try SourceScan.censusSources(under: gone)
        }
    }

    @Test("a file is no root")
    func fileRootThrows() {
        let file = root.appendingPathComponent("Package.swift")
        #expect(throws: SourceScan.MissingRoot.self) {
            try SourceScan.swiftSources(under: file)
        }
    }

    @Test("a real root lists its Swift files")
    func realRootLists() throws {
        let files = try SourceScan.censusSources(
            under: root.appendingPathComponent("Sources/KiwiDesk")
        )
        #expect(files.count > 100)
        #expect(files.allSatisfy { $0.pathExtension == "swift" })
    }
}
