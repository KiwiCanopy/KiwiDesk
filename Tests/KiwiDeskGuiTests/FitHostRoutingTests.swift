import Foundation
import Testing

/// A suite that hosts its views by hand pays again for what `FitHost`
/// saves (#4478). The needle is the property and the initializer label
/// both, so it also stops a controller that is cheap to host. It cannot
/// see an `NSHostingView` in a window, which most small renders are.
@Suite("Fit suites share one window (#4478)", .tags(.census))
struct FitHostRoutingTests {
    @Test("only FitHost puts a view controller in a window")
    func oneHome() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Tests/KiwiDeskGuiTests")
        let own = URL(fileURLWithPath: #filePath).lastPathComponent
        var hosts: Set<String> = []
        for file in try SourceScan.censusSources(under: root)
        where file.lastPathComponent != own {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            if source.contains("contentViewController") {
                hosts.insert(file.lastPathComponent)
            }
        }
        #expect(hosts == ["FitHost.swift"])
    }
}
