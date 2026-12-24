import Foundation
import Testing

@testable import KiwiDesk

/// A list joins in the app's locale, never the host's (#1436). By
/// needle: an assertion on the joiner word would read the host.
@Suite("Localized list door", .tags(.census))
struct LocalizedListTests {
    private static let tree = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk")

    private static func text(_ file: URL) throws -> String {
        SourceScan.stripComments(
            try String(contentsOf: file, encoding: .utf8)
        )
    }

    @Test("the door joins in the app's locale")
    func doorReadsTheAppLocale() throws {
        let door = try Self.text(
            Self.tree.appendingPathComponent(
                "Settings/Components/Common/LocalizedList.swift"
            )
        )
        #expect(door.contains("formatter.locale = Locale("))
        #expect(
            door.contains("LocalizationManager.shared.effectiveLocale")
        )
    }

    /// So no second site can regress to the class method, which
    /// joins in `Locale.current`.
    @Test("the door alone spells the formatter")
    func oneFormatterInTheTree() throws {
        let homes = try SourceScan.censusSources(under: Self.tree)
            .filter { try Self.text($0).contains("ListFormatter") }
            .map(\.lastPathComponent)
        #expect(homes == ["LocalizedList.swift"])
    }
}
