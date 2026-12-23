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
        #expect(SettingsShellWidth.minimum == 720)
        #expect(SettingsShellWidth.goalMinimum == 600)
        #expect(SettingsShellWidth.minimumHeight == 480)
        #expect(SettingsShellWidth.railBreakpoint == 844)
        #expect(SettingsShellWidth.sidebarSpan == 216)
        #expect(SettingsShellWidth.railSpan == 92)
        #expect(SettingsTheme.contentMaxWidth == 720)
        // The 628 pt column every strip is measured at, and the
        // 508 pt goal the rows that fit it already hold.
        #expect(SettingsShellWidth.narrowestColumn == 628)
        #expect(SettingsShellWidth.goalColumn == 508)
    }

    /// The column is the window less what the shell draws beside
    /// it, capped: the rail below the breakpoint, the sidebar from
    /// it, and nothing in Simple.
    @Test("the column is what the window draws")
    func columnIsDrawn() {
        let col = SettingsShellWidth.column
        #expect(col(720, false) == 628)
        #expect(col(843, false) == 720)
        #expect(col(844, false) == 628)
        #expect(col(900, false) == 684)
        #expect(col(2000, false) == 720)
        #expect(col(720, true) == 720)
        #expect(col(2000, true) == 720)
        let low = SettingsShellWidth.minimum
        for window in stride(from: low, through: 1600, by: 1) {
            let cap = SettingsTheme.contentMaxWidth
            #expect(col(window, false) <= cap)
            #expect(
                col(window, false) >= SettingsShellWidth.narrowestColumn
            )
        }
    }

    /// The sidebar shows once it leaves the minimum window's column,
    /// whatever the minimum: no window wider than it draws less.
    @Test("the sidebar never narrows the column below the minimum's")
    func breakpointKeepsTheColumn() {
        let shell = SettingsShellWidth.self
        for minimum: CGFloat in [600, 720] {
            let floor = minimum - shell.railSpan
            let bp = shell.breakpoint(minimum: minimum)
            #expect(bp - shell.sidebarSpan == floor)
        }
        let col = { shell.column(window: $0, simple: false) }
        let bp = shell.railBreakpoint
        #expect(col(bp) == shell.narrowestColumn)
        #expect(col(bp - 1) > shell.narrowestColumn)
        // Retire goal* once the minimum reaches it.
        #expect(shell.goalMinimum < shell.minimum)
        let derived = shell.breakpoint(minimum: shell.minimum)
        #expect(shell.railBreakpoint == derived)
        #expect(shell.goalColumn == shell.goalMinimum - shell.railSpan)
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
        let column = SettingsShellWidth.column(window: width, simple: false)
        #expect(column == 684)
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
