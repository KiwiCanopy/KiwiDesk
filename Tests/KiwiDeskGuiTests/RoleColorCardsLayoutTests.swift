import Foundation
import Testing

/// The role groups stand in one column (#1857, #4152 ▸ Ruling 5):
/// side by side in the capped page column their localized labels
/// clip.
@Suite("Role groups stand in one column")
struct RoleColorCardsLayoutTests {
    @Test("the role cards stack")
    func cardsStack() throws {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Colors/"
                    + "RoleColorCards.swift"
            )
        let source = try SourceScan.strippedSource(at: url)
            .filter { !$0.isWhitespace }
        #expect(
            source.contains(
                "VStack(alignment:.leading,spacing:20){"
                    + "ForEach(ColorRole.allCases"
            )
        )
        #expect(!source.contains("HStackLayout("))
    }
}
