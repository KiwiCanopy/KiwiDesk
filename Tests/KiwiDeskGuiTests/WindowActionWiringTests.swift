import Foundation
import Testing

/// The window actions' wirings no behaviour test can see (#1518).
/// `BarWindowActionRowsTests` asserts the refusal's log line,
/// written before the pill, and records the activate and the
/// press in separate arrays, so a cue that stopped drawing, or an
/// activate moved after the press, leaves it green; and every
/// suite that presses injects its own seams, so both
/// `makeTestCore` twins losing their inert pins reds nothing.
@Suite("Window actions stay wired (#1518)")
struct WindowActionWiringTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    private static func stripped(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined()
    }

    /// The cue draws, through the one refusal-pill door, on the
    /// window `cueWindow(for:)` picked.
    @Test("a refused window action draws its pill")
    func cueDraws() throws {
        let body = Self.stripped(
            try SourceScan.functionBody(
                of: "cueWindowAction",
                in: "KiwiCore+WindowActions.swift",
                under: "Commands"
            )
        )
        #expect(body.contains("letwindow=cueWindow(for:target)"))
        #expect(body.occurrences(of: "flashRefusalPill(window,") == 1)
    }

    /// Activate, then press: the owner's ruling (2026-09-30), since
    /// some apps ignore a menu press while in the background.
    @Test("New Window activates the app before it presses")
    func activateBeforePress() throws {
        let command = try SourceScan.functionBody(
            of: "newWindow",
            in: "KiwiCore+WindowActions.swift",
            under: "Commands"
        )
        // The verb asks the shared press to activate (#3704).
        #expect(command.contains("activates: true"))
        let body = try SourceScan.functionBody(
            of: "pressNewWindowRow",
            in: "KiwiCore+WindowActions.swift",
            under: "Commands"
        )
        let activate = try #require(
            body.range(of: "activateApp(")
        )
        let press = try #require(
            body.range(of: "windowActions.newWindow(")
        )
        #expect(activate.lowerBound < press.lowerBound)
    }

    /// Both twins keep every pin: without them a suite that
    /// runs `new_window`, or presses a plate's button (#3854),
    /// activates and walks a real app.
    @Test("both test cores pin the window actions inert")
    func testCoresPin() throws {
        for target in ["KiwiDeskCoreTests", "KiwiDeskGuiTests"] {
            // Comments stripped: a commented-out pin is no pin.
            let source = try ["TestCore", "TestCoreDesktopPins"].map {
                try SourceScan.strippedSource(
                    at: Self.root.appendingPathComponent(
                        "Tests/\(target)/\($0).swift"
                    )
                )
            }.joined(separator: "\n")
            for pin in [
                "core.openOrFocus.activate = { _ in }",
                "core.windowActions.newWindow = { _, _ in }",
                "core.windowActions.close = { _, _ in }",
                "core.windowActions.minimize = { _, _ in }",
                "core.windowActions.closeUntracked = { _, _, _ in }",
                "core.windowActions.closeAway = { _, _, _ in }",
                "core.windowActions.closeOwn = { _, _ in }",
                "core.windowActions.minimizeOwn = { _, _ in }",
                "core.windowActions.unminimizeOwn = { _ in }",
                "core.windowActions.setHidden = { _, _ in }",
            ] {
                #expect(source.occurrences(of: pin) == 1, "\(target): \(pin)")
            }
        }
    }

    /// No fixture has a real window to misname, so the order is read.
    @Test("an away window's element names it before its button is pressed")
    func awayCloseChecksTheWindow() throws {
        let source = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDeskCore/Commands/KiwiCore+WindowActions.swift"
            )
        ).filter { !$0.isWhitespace }
        for needle in [
            "Void=Self.pressCloseAway",
            "AXHelper.windowID(of:window)!=id"
                + "||AXWindowActions.pressClose(window)",
        ] {
            #expect(
                source.components(separatedBy: needle).count == 2,
                "\(needle)"
            )
        }
    }
}
