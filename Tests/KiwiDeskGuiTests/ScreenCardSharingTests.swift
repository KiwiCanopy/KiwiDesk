import Foundation
import Testing

@testable import KiwiDesk

/// The Screens page and the New Screen Setup window draw one screen
/// card, one header and one number badge (#3648 ▸ owner,
/// 2026-11-30): each takes `ScreenCardFrame`, `ScreenCardHeader` and
/// `ScreenNumberMenu`, the window lays them out through the Screens
/// arrangement, and it draws no plate, outline or pop-up of its own.
/// Off the main actor: a read of three files.
@Suite("One screen card for Settings and the setup window (#3648)")
struct ScreenCardSharingTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    private func source(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(path)
        )
    }

    private func flat(_ path: String) throws -> String {
        try source(path).filter { !$0.isWhitespace }
    }

    private let screens = "Sources/KiwiDesk/Settings/Components/Screens/"
    private let window =
        "Sources/KiwiDesk/NewScreenSetup/NewScreenSetupPicture.swift"

    @Test("both pictures draw the shared card and header")
    func cardIsShared() throws {
        #expect(
            try flat(screens + "ScreenCard.swift").contains("ScreenCardFrame(")
        )
        let pane = try flat(screens + "ScreenAreaPane.swift")
        #expect(pane.contains("ScreenCardHeader("))
        let picture = try flat(window)
        #expect(picture.contains("ScreenCardFrame("))
        #expect(picture.contains("ScreenCardHeader("))
        #expect(picture.contains("ScreenArrangement.layout("))
    }

    /// Any spelling of a shape, a pop-up or a menu in the window's
    /// picture is a drawing of its own beside the shared one.
    @Test("the window draws no card or pop-up of its own")
    func windowDrawsNoCopy() throws {
        let picture = try source(window)
        for name in ["RoundedRectangle", "Menu", "Picker", "UpdatePopUp"] {
            let pattern = try Regex(#"\b"# + name + #"\s*[({]"#)
            #expect(
                !picture.contains(pattern),
                Comment(rawValue: "the picture spells \(name)")
            )
        }
        // A plate or outline in any shape: a fill, a background or
        // a stroke of its own.
        let flatPicture = try flat(window)
        #expect(!flatPicture.contains(".stroke"))
        #expect(!flatPicture.contains("SettingsTheme.sunken"))
        #expect(!flatPicture.contains(".background("))
        // The header's badge is the card's one drawing of the number
        // (owner, 2026-11-30, #3648). An allow-list of the picture's
        // texts, so no spelling or alias of the number slips past; it
        // trades a new text owing an entry here.
        let texts = flatPicture.components(separatedBy: "Text(")
            .dropFirst()
        #expect(!texts.isEmpty)
        for text in texts {
            #expect(
                ["line)", "tag)"].contains {
                    text.hasPrefix($0)
                },
                Comment(rawValue: "an unlisted Text(\(text.prefix(30))")
            )
        }
    }

    /// The window's Space chip draws only its Space's name, so the
    /// header's badge stays the card's one drawing of a number, and
    /// a card names the main screen through the shared header.
    @Test("the window's chips draw no number of their own")
    func chipsDrawNoNumber() throws {
        let chip = try flat(
            "Sources/KiwiDesk/NewScreenSetup/NewScreenSetupSpaceChip.swift"
        )
        let texts = chip.components(separatedBy: "Text(").dropFirst()
        #expect(!texts.isEmpty)
        for text in texts {
            #expect(
                text.hasPrefix("space.raw)"),
                Comment(rawValue: "an unlisted Text(\(text.prefix(30))")
            )
        }
        #expect(try flat(window).contains("ScreenCardHeader.spokenName("))
    }

    /// The Settings card draws no plate or outline beside the frame.
    @Test("the Settings card draws no plate or outline of its own")
    func cardDrawsNoCopy() throws {
        let card = try flat(screens + "ScreenCard.swift")
        #expect(!card.contains(".stroke"))
        #expect(!card.contains("SettingsTheme.sunken"))
    }

    /// The header's badge stands inside the frame's content, on the
    /// card's plate, as on the Screens page (#3648).
    @Test("the window's badge stands on the card plate")
    func badgeIsOnThePlate() throws {
        let picture = try flat(window)
        // The header opens the frame's content closure: an overlay
        // or a sibling after the frame breaks the run.
        #expect(
            picture.contains(
                "edgeHovers:false){VStack(alignment:.leading,spacing:4){"
                    + "ScreenCardHeader("
            )
        )
        let header2 = try flat(screens + "ScreenCardHeader.swift")
        #expect(header2.contains("ScreenNumberMenu("))
    }
}
