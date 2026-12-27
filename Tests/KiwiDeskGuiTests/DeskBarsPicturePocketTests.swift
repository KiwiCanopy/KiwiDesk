import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The desk picture's shelf draws the pocket as a section only
/// where the engine does: beside a bar shown at rest, never beside an
/// Auto bar a reveal brings (#3432).
@Suite("Desk bars picture pocket section (#3432)")
@MainActor
struct DeskBarsPicturePocketTests {
    private func tile(_ visibility: ShelfVisibility) -> DeskBarsPicture {
        var settings = TilingSettings()
        settings.spaceBarStyle.visibility = visibility
        // The App Bar on an edge of its own, so the Space Bar alone
        // decides the pocket's edge.
        settings.appBarStyle.edge = .bottom
        settings.kiwishelf.pocketEdge = settings.spaceBarStyle.edge
        return DeskBarsPicture(settings: settings, pocketStands: true)
    }

    @Test("beside an Auto bar the picture draws no pocket section")
    func autoDrawsNoSection() {
        let edge = TilingSettings().spaceBarStyle.edge
        // Control: beside an Always bar it is a section.
        #expect(tile(.always).pocketIsSection(on: edge))
        #expect(!tile(.auto).pocketIsSection(on: edge))
    }

    @Test("the strip keeps the slot and draws by the verdict")
    func stripTakesTheVerdict() throws {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/"
                    + "Components/DeskPicture/DeskBarsPicture.swift"
            )
        let source = try String(contentsOf: file, encoding: .utf8)
        #expect(source.contains("pocketSection: pocketIsSection(on: edge)"))
    }
}
