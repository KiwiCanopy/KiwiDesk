import Foundation
import Testing

/// What the update alerts' views hand their buttons (#3937), read
/// from source with the whitespace dropped, since no headless test
/// presses a key or hovers. It proves the wiring, never that a
/// press lands.
@Suite("Update alert wiring (#3937)")
struct UpdateAlertWiringTests {
    private static func source(_ name: String) throws -> String {
        let file = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Updates/\(name).swift")
        let text = try SourceScan.blankedSource(at: file)
            .filter { !$0.isWhitespace }
        try #require(!text.isEmpty)
        return text
    }

    /// With no close button drawn, Escape is how a reader without
    /// the pointer leaves either window.
    @Test("Return retries; Escape answers OK and cancels the check")
    func shortcuts() throws {
        let failed = try Self.source("UpdateCheckFailedWindowController")
        #expect(
            failed.contains(
                "action:tryAgain)"
                    + ".buttonStyle(UpdateAlertButtonStyle(prominent:true))"
                    + ".keyboardShortcut(.defaultAction)"
            )
        )
        #expect(
            failed.contains(
                "action:ok)"
                    + ".buttonStyle(UpdateAlertButtonStyle(prominent:false))"
                    + ".keyboardShortcut(.cancelAction)"
            )
        )
        #expect(
            try Self.source("UpdateCheckingWindowController").contains(
                "action:cancel)"
                    + ".buttonStyle(UpdateAlertButtonStyle(prominent:false))"
                    + ".keyboardShortcut(.cancelAction)"
            )
        )
    }

    @Test("the button draws its own state, ink and width")
    func faceReadsItsState() throws {
        let style = try Self.source("UpdateAlertButtonStyle")
        for needle in [
            "prominent:prominent,pressed:configuration.isPressed,"
                + "hovered:hovered)",
            ".onHover{hovered=$0}",
            "prominent?SettingsTheme.accentInk:SettingsTheme.ink)",
            ".frame(maxWidth:.infinity)",
        ] {
            #expect(style.contains(needle), "\(needle)")
        }
    }

    @Test("the alert mounts the update windows' ground")
    func mountsTheGround() throws {
        #expect(
            try Self.source("UpdateAlertLayout")
                .contains(".updateWindowGround()")
        )
    }
}
