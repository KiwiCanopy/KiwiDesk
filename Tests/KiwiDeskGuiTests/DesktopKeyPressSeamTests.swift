import Foundation
import Testing

/// What only the source can say of the Desktop key press (#3931).
/// Off the main actor: it reads every file of Core.
@Suite("Desktop key press seams (#3931)", .tags(.census))
struct DesktopKeyPressSeamTests {
    private static let core = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDeskCore")

    /// No test core starts, so the launch's call is read here, ahead
    /// of the config that could press.
    @Test("start pays what a killed run owes before the config loads")
    func startPays() throws {
        let source = try SourceScan.strippedSource(
            at: Self.core.appendingPathComponent(
                "App/KiwiCore+Boot.swift"
            )
        )
        let start = try #require(source.range(of: "public func start()"))
        let body = source[start.upperBound...]
        let pay = try #require(
            body.range(of: "desktopMemory.keyPress.payOwed()")
        )
        let load = try #require(
            body.range(of: " loadConfigCarryingSync()")
        )
        #expect(pay.lowerBound < load.lowerBound)
    }

    /// A second press object keeps its own record of what it owes,
    /// and a second setter keeps none.
    @Test("one press is built, and one file sets a shortcut")
    func onePressOneSetter() throws {
        var built: [String] = []
        var setters: [String] = []
        for file in try SourceScan.censusSources(under: Self.core) {
            let source = try SourceScan.strippedSource(at: file)
            if source.contains("DesktopKeyPress()") {
                built.append(file.lastPathComponent)
            }
            if source.contains("SkyLight.setSymbolicHotkey(") {
                setters.append(file.lastPathComponent)
            }
        }
        #expect(built == ["DesktopMemory.swift"])
        #expect(setters == ["DesktopKeyPress.swift"])
    }

    /// The file `HoverFocusWiringTests` lets post an event: it posts
    /// at one place, and only an event built here from a key it never
    /// retypes. At the session, or the hardware state would no longer
    /// say what the user holds (#4522).
    @Test("the one posted event is a key")
    func postsOnlyAKey() throws {
        let source = try SourceScan.strippedSource(
            at: Self.core.appendingPathComponent(
                "OS/KeyPoster.swift"
            )
        )
        func count(_ pattern: String) throws -> Int {
            try NSRegularExpression(pattern: pattern).numberOfMatches(
                in: source,
                range: NSRange(source.startIndex..., in: source)
            )
        }
        #expect(try count(#"\.post\s*\("#) == 1)
        #expect(try count(#"\.post\(tap: \.cgSessionEventTap\)"#) == 1)
        // Swapped, a correction would post the stuck modifier again.
        let read = #":[^=]*=\s*\{\s*CGEventSource\.flagsState\(\."#
        #expect(try count("var held" + read + "hidSystemState") == 1)
        #expect(try count("var shown" + read + "combinedSessionState") == 1)
        #expect(try count(#"CGEvent\s*\("#) == 1)
        #expect(
            try count(#"CGEvent\s*\(\s*keyboardEventSource\s*:"#) == 1
        )
        #expect(try count(#"\.type\s*=[^=]"#) == 0)
    }

    /// The Desktop press sends one at a time and the paste asks its
    /// conditions first, so a third caller would skip both, and the
    /// seams `makeTestCore` pins.
    @Test("two files alone press a key")
    func twoPressAKey() throws {
        var callers: [String] = []
        let tree = Self.core.deletingLastPathComponent()
        for file in try SourceScan.censusSources(under: tree)
        where try SourceScan.strippedSource(at: file)
            .contains("KeyPoster(")
        {
            callers.append(file.lastPathComponent)
        }
        #expect(
            callers.sorted() == [
                "DesktopKeyPress.swift", "PasteKeyPress.swift",
            ]
        )
    }

    /// A paste (#4167) builds no event of its own, and is pressed
    /// from the one seam `makeTestCore` pins.
    @Test("a paste posts the same key event, from one caller")
    func pasteReusesTheKey() throws {
        let paste = try SourceScan.strippedSource(
            at: Self.core.appendingPathComponent("OS/PasteKeyPress.swift")
        )
        #expect(paste.contains("KeyPoster().press(shortcut())"))
        let desktop = try SourceScan.strippedSource(
            at: Self.core.appendingPathComponent("OS/DesktopKeyPress.swift")
        )
        #expect(desktop.contains("{ KeyPoster().press($0) }"))
        // The test layout has one V, so only the source can say this.
        #expect(paste.contains("= LayoutKeyGlyph.commandKeyCode(for:)"))
        #expect(!paste.contains("CGEvent("))
        #expect(!paste.contains(".type"))
        var callers: [String] = []
        for file in try SourceScan.censusSources(under: Self.core)
        where try SourceScan.strippedSource(at: file)
            .contains("PasteKeyPress.press(")
        {
            callers.append(file.lastPathComponent)
        }
        #expect(callers == ["KiwiCore+ConfigArtifacts.swift"])
    }
}
