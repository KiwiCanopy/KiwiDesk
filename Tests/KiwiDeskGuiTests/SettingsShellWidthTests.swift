import Foundation
import Testing

@testable import KiwiDesk

/// The Settings window's widths (#4152 ▸ Rulings 5 and 6): the
/// minimum, the rail and the page column. Nothing sheds by width
/// since #4152, so what is left to hold is the geometry every fit
/// check measures at and the column a window actually draws.
@Suite("Settings shell width")
struct SettingsShellWidthTests {
    private static let root = SourceScan.repoRoot(
        from: #filePath
    )

    /// The ruled numbers, restated on purpose: a ruling has nothing
    /// to derive from, so a retune has to edit a test that says so.
    @Test("the widths are the ruled ones")
    func widthsAreRuled() {
        #expect(SettingsShellWidth.minimum == 600)
        #expect(SettingsShellWidth.minimumHeight == 480)
        #expect(SettingsShellWidth.railBreakpoint == 760)
        #expect(SettingsShellWidth.sidebarSpan == 216)
        #expect(SettingsShellWidth.railSpan == 92)
        #expect(SettingsTheme.contentMaxWidth == 720)
        // Rule 6: the 508 pt column every strip is measured at.
        #expect(SettingsShellWidth.narrowestColumn == 508)
    }

    /// The column is the window less what the shell draws beside
    /// it, capped: the rail below 760, the sidebar from 760, and
    /// nothing in Simple.
    @Test("the column is what the window draws")
    func columnIsDrawn() {
        let col = SettingsShellWidth.column
        #expect(col(600, false) == 508)
        #expect(col(759, false) == 667)
        #expect(col(760, false) == 544)
        #expect(col(900, false) == 684)
        #expect(col(2000, false) == 720)
        #expect(col(600, true) == 600)
        #expect(col(2000, true) == 720)
        for window in stride(from: 600.0, through: 1600, by: 1) {
            let cap = SettingsTheme.contentMaxWidth
            #expect(col(window, false) <= cap)
            #expect(col(window, false) >= 508)
        }
    }

    /// A window with no saved frame opens with the sidebar, never
    /// the rail.
    @Test("a first launch keeps the sidebar")
    @MainActor
    func firstLaunchKeepsTheSidebar() {
        let width = SettingsWindowController.firstRunWidth
        #expect(width == 900)
        #expect(SettingsWindowController.firstRunHeight == 640)
        #expect(!SettingsShellWidth.drawsRail(window: width))
        #expect(width >= SettingsShellWidth.minimum)
    }

    /// The shell spends both floors through the constants, so the
    /// window cannot resize below the column every fit check reads.
    @Test("the shell's minimums are the ruled minimums")
    func shellSpendsTheMinimum() throws {
        let source = try squashed(
            "Sources/KiwiDesk/Settings/SettingsView.swift"
        )
        #expect(
            source.contains(
                ".frame(minWidth:SettingsShellWidth.minimum,"
                    + "minHeight:SettingsShellWidth.minimumHeight)"
            )
        )
    }

    private func squashed(_ path: String) throws -> String {
        let url = Self.root.appendingPathComponent(path)
        let raw = try String(contentsOf: url, encoding: .utf8)
        #expect(!raw.isEmpty)
        return SourceScan.stripComments(raw)
            .split(whereSeparator: \.isWhitespace)
            .joined()
    }
}
