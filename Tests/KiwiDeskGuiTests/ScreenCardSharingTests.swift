import Foundation
import Testing

@testable import KiwiDesk

/// The Screens page and the New Screen Setup window draw one screen
/// card and one number badge (#3648 ▸ owner, 2026-11-30): each takes
/// `ScreenCardFrame` and `ScreenNumberMenu`, and neither draws a
/// plate, an outline or a number pop-up of its own. Off the main
/// actor: a read of four files.
@Suite("One screen card for Settings and the setup window (#3648)")
struct ScreenCardSharingTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    private func source(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(path)
        ).filter { !$0.isWhitespace }
    }

    private let screens = "Sources/KiwiDesk/Settings/Components/Screens/"
    private let window =
        "Sources/KiwiDesk/NewScreenSetup/NewScreenSetupPicture.swift"

    @Test("both pictures draw the shared card")
    func cardIsShared() throws {
        let card = try source(screens + "ScreenCard.swift")
        let picture = try source(window)
        for text in [card, picture] {
            #expect(text.contains("ScreenCardFrame("))
            #expect(!text.contains(".fill(SettingsTheme.sunken)"))
            #expect(!text.contains(".strokeBorder("))
        }
    }

    @Test("both badges draw the shared number menu")
    func badgeIsShared() throws {
        let badge = try source(screens + "ScreenNumberBadge.swift")
        let picture = try source(window)
        #expect(badge.contains("ScreenNumberMenu(number:number,"))
        #expect(picture.contains("ScreenNumberMenu(number:screen.number,"))
        #expect(!picture.contains("UpdatePopUp("))
        #expect(!picture.contains("Menu{"))
    }

    @Test("the window lays its cards out by the Screens arrangement")
    func arrangementIsShared() throws {
        #expect(
            try source(window).contains("ScreenArrangement.layout(")
        )
    }
}
