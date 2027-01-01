import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// `scripts/test-desk` and the app agree on the test desk (#3121):
/// the defaults suite `down` deletes is the one the app writes, and
/// the keys `up` seeds past the first-run tour are the app's own.
/// A drifted name leaves the suite behind, the tour up, or a
/// loaded service unrefused.
@Suite("Test desk script parity (#3121)")
struct TestDeskScriptTests {
    private static let script = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("scripts/test-desk")

    @Test("the script names the app's suite and seeds its keys")
    func scriptMatchesTheApp() throws {
        // Comment lines dropped, so a commented-out seed reds.
        let text = try String(contentsOf: Self.script, encoding: .utf8)
            .split(separator: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("#") }
            .joined(separator: "\n")
        #expect(text.contains("SUITE=\"\(TestDesk.defaultsSuite)\""))
        #expect(text.contains("LABEL=\"\(ServiceManager.label)\""))
        #expect(text.contains("gui/$(id -u)/$LABEL"))
        // One assignment each, so a later one cannot rename either.
        for name in ["SUITE=", "LABEL="] {
            let lines = text.split(separator: "\n")
                .filter { $0.hasPrefix(name) }
            #expect(lines.count == 1, "\(name)")
        }
        for key in [
            TilingConsent.key, OnboardingDiscovery.key,
            WhatsNewRecord.lastRunKey,
        ] {
            #expect(
                text.contains("defaults write \"$SUITE\" \(key) "),
                "\(key) is not seeded"
            )
        }
    }

    /// Once stopped, the owner's KiwiDesk has no sizes left to record,
    /// and nothing can take them before it runs again. No test runs
    /// these arms: they would stop the real one.
    @Test(
        "a swap records the owner's sizes, and gives them back last",
        arguments: [
            (
                "scripts/test-desk", "up)", "down)",
                #"stop pids_of "$PREV""#, #"open "$PREV""#
            ),
            (
                measureScripts + "swap-instance.sh", "start)", "restore)",
                #"stop "$PREV" || exit 1"#, #"launch "$PREV" || exit 1"#
            ),
            (
                measureScripts + "fixture-desk.sh", "up)", "down)",
                #"stop "$PREV" || exit 1"#, #"if launch "$PREV"; then"#
            ),
        ]
    )
    func recordsBeforeTheStop(
        path: String,
        out: String,
        back: String,
        stop: String,
        reopen: String
    ) throws {
        let text = try String(
            contentsOf: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(path),
            encoding: .utf8
        )
        func arm(_ name: String) throws -> [String] {
            let start = try #require(text.range(of: "\n\(name)\n"))
            let rest = text[start.upperBound...]
            let end = try #require(rest.range(of: "\n    ;;\n"))
            return rest[..<end.lowerBound].split(separator: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
        }
        func line(_ start: String, in arm: [String]) throws -> Int {
            try #require(
                arm.firstIndex { $0.hasPrefix(start) },
                "\(path): no line starts \(start)"
            )
        }
        let quits = try arm(out)
        let record = try line(#"record_sizes "$PREV" "#, in: quits)
        #expect(
            quits[record + 1].hasPrefix("|| {")
                && quits[record + 1].hasSuffix("exit 1; }"),
            "\(path) quits KiwiDesk though nothing was recorded"
        )
        #expect(try record < line(stop, in: quits))
        let returns = try arm(back)
        #expect(
            try line(reopen, in: returns)
                < line(#"give_back_sizes "$PREV" "#, in: returns)
        )
    }

    private static let measureScripts =
        ".claude/skills/measure-work/scripts/"

    /// The desk tools open only the subject a run builds (#4203): a
    /// stock app holds the owner's documents, and AppleScript's word
    /// on its windows is what misreported one. Needles are spelled in
    /// pieces so a scan of this file never matches them.
    @Test(
        "no desk tool drives one of the owner's apps",
        arguments: [
            "scripts/test-desk",
            ".claude/skills/measure-work/scripts/fixture-desk.sh",
        ]
    )
    func drivesNoOwnerApp(path: String) throws {
        let text = try String(
            contentsOf: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(path),
            encoding: .utf8
        )
        // Out of a comment, and a gutted read would pass every
        // needle below.
        let code = text.split(separator: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("#") }
            .joined(separator: "\n")
        #expect(code.contains("\"$HERE/scripts/desk-subject\""), "\(path)")
        for needle in [
            "osa" + "script", "Text" + "Edit", "Script " + "Editor",
            "com.apple." + "textedit", "com.apple." + "scripteditor",
        ] {
            #expect(!text.contains(needle), "\(path) names \(needle)")
        }
    }

    /// A bundle with an id and a feed, which an updater takes.
    private static func fedBundle() throws -> Bundle {
        let app = testTemporaryDirectory.appendingPathComponent(
            "Fed-\(UUID().uuidString).app"
        )
        let contents = app.appendingPathComponent("Contents")
        try FileManager.default.createDirectory(
            at: contents,
            withIntermediateDirectories: true
        )
        let plist: [String: Any] = [
            "CFBundleIdentifier": "org.kiwidesk.fed-probe",
            "SUFeedURL": "https://example.invalid/appcast.xml",
        ]
        try PropertyListSerialization.data(
            fromPropertyList: plist,
            format: .xml,
            options: 0
        ).write(to: contents.appendingPathComponent("Info.plist"))
        return try #require(Bundle(url: app))
    }

    @Test("a test desk takes no updater, a fed bundle otherwise does")
    @MainActor
    func noUpdaterOnATestDesk() throws {
        let fed = try Self.fedBundle()
        #expect(AppUpdaterFactory.isBundled(fed, testDesk: false))
        #expect(!AppUpdaterFactory.isBundled(fed, testDesk: true))
    }
}
