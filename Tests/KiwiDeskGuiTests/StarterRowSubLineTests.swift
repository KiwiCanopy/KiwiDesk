import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Built-in Starter row says in one sub-line why it carries no
/// counters, and its Restore names what it restores (#3769 item 9,
/// #3644's last ruling).
@Suite("Starter row sub-line (#3769)")
@MainActor
struct StarterRowSubLineTests {
    private func row() throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Sections/"
                    + "ProfilesSection+BuiltIn.swift"
            )
        return try SourceScan.strippedSource(at: url)
            .split(whereSeparator: \.isWhitespace).joined()
    }

    @Test("the sub-line reads under the name, and no counters draw")
    func subLine() throws {
        LocalizationManager.shared.select("en")
        #expect(
            ProfilesSection.starterAdapts
                == "Adapts to the screens you connect, any number and "
                + "any size."
        )
        let row = try row()
        #expect(
            row.contains(
                "Text(Self.starterAdapts).font(.caption)"
                    + ".foregroundStyle(.secondary)"
            )
        )
        #expect(!row.contains("ProfileCounters("))
        // Plain text: no value hung on the name.
        #expect(!row.contains("accessibilityValue"))
    }

    @Test("Restore names the screens it restores for")
    func restoreHelp() throws {
        #expect(
            try row().contains(
                "\"RestoretheStarterforthescreensconnectednow\""
            )
        )
    }

    /// Both confirm texts say the other counts come back on their
    /// own (#3769, owner 2026-12-01).
    @Test("the restore confirm says other counts set up again")
    func confirmNamesOtherCounts() throws {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/"
                    + "SettingsModel+StarterRestore.swift"
            )
        let source = try SourceScan.strippedSource(at: url)
            .split(whereSeparator: \.isWhitespace).joined()
        let sentence =
            "can'tundothis.Otherscreencountsaresetup\"+\"again"
            + "whenyouconnectthem.\""
        #expect(source.occurrences(of: sentence) == 2)
    }
}
