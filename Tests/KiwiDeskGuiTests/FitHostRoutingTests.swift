import Foundation
import Testing

/// A window made around its view controller lays out and measures the
/// view on its own first, which a suite over every language pays each
/// time (#4478); `FitHost` makes the window before. The needle is that
/// construction alone, so reading a window's controller and a popover
/// stay free. It trips on a string that spells it, and cannot see the
/// other two costs: a view left filled on close, and turns that wait.
@Suite("No GUI test makes a window around a view (#4478)", .tags(.census))
struct FitHostRoutingTests {
    private static func makesAWindow(_ source: String) -> Bool {
        SourceScan.stripComments(source)
            .filter { !$0.isWhitespace }
            .contains("(contentViewController:")
    }

    @Test("a fit suite hosts through FitHost")
    func oneWay() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Tests/KiwiDeskGuiTests")
        let own = URL(fileURLWithPath: #filePath).lastPathComponent
        let files = try SourceScan.censusSources(under: root)
        #expect(files.count > 1000, "the scan read too little")
        let making = try files.filter {
            try $0.lastPathComponent != own
                && Self.makesAWindow(String(contentsOf: $0, encoding: .utf8))
        }
        #expect(
            making.isEmpty,
            "use FitHost: \(making.map(\.lastPathComponent))"
        )
    }

    @Test("the needle sees the construction and nothing beside it")
    func needle() {
        #expect(Self.makesAWindow("NSWindow(contentViewController: host)"))
        #expect(
            Self.makesAWindow("NSPanel(\n    contentViewController: host\n)")
        )
        #expect(!Self.makesAWindow("window.contentViewController?.view"))
        #expect(!Self.makesAWindow("popover.contentViewController = host"))
        #expect(!Self.makesAWindow("// NSWindow(contentViewController: a)"))
    }
}
