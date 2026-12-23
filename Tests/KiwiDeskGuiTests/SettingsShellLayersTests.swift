import Foundation
import Testing

@testable import KiwiDesk

/// The shell's layers (#4152 ▸ Ruling 7): the header's ground and the
/// one switch are the shell's, and each root brings its own title
/// block and inset, so a root can leave without moving either.
@Suite("Settings shell layers", .tags(.census))
struct SettingsShellLayersTests {
    private static let settings = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk/Settings")

    private func squashed(_ file: String) throws -> String {
        let source = try SourceScan.strippedSource(
            at: Self.settings.appendingPathComponent(file)
        )
        #expect(!source.isEmpty)
        return source.filter { !$0.isWhitespace }
    }

    /// A second switch inside a title block would leave with it.
    @Test("one switch is drawn, by the shell's header")
    func oneSwitch() throws {
        var sites: [String] = []
        let files = try SourceScan.censusSources(under: Self.settings)
        #expect(files.count > 100)
        for file in files {
            let source = try SourceScan.strippedSource(at: file)
                .filter { !$0.isWhitespace }
            let drawn = source.occurrences(of: "SettingsRootSwitch(model:")
            sites += Array(repeating: file.lastPathComponent, count: drawn)
        }
        // The switch's own file spells it once more, as hidden room.
        #expect(
            sites.sorted() == [
                "SettingsRootSwitch.swift", "SettingsShellHeader.swift",
            ]
        )
        #expect(
            try squashed("SettingsRootSwitch.swift")
                .contains(
                    "SettingsRootSwitch(model:model).disabled(true).hidden()"
                )
        )
    }

    /// A block reading the shown root would swap its title while it
    /// leaves.
    @Test("a title block is told its root")
    func blocksAreToldTheirRoot() throws {
        let blocks = try SourceScan.censusSources(under: Self.settings)
            .map(\.lastPathComponent)
            .filter { $0.hasPrefix("SettingsHeaderBar") }
        #expect(blocks.count >= 4)
        for file in blocks {
            let source = try squashed(file)
            #expect(!source.contains("showsSimple"), "\(file)")
            #expect(!source.contains("settingsRoot"), "\(file)")
        }
        // Each is handed its own root, and only Advanced's is inset.
        #expect(
            try squashed("SettingsView.swift").contains(
                "ifmodel.showsSimple{"
                    + "SettingsHeaderBar(model:model,root:.simple)"
                    + ".arrivalStep(0)"
                    + ".transition(ShellRootTransition(root:.simple))}else{"
                    + "SettingsHeaderBar(model:model,root:.advanced)"
                    + ".arrivalStep(0).padding(.leading,span)"
                    + ".transition(ShellRootTransition(root:.advanced))}"
            )
        )
    }

    /// The switch is drawn over the title rows, so a row without its
    /// room runs its title under it.
    @Test("every title row leaves the switch its room")
    func rowsLeaveTheSwitchRoom() throws {
        let page = try squashed("SettingsHeaderBar+Fit.swift")
        // `inline`, which also draws the chip, and `stacked`.
        #expect(page.contains(".fixedSize()}switchRoom}"))
        #expect(page.contains("Spacer(minLength:12)switchRoom}"))
        #expect(
            try squashed("SettingsHeaderBar+Simple.swift").contains(
                "Spacer(minLength:12)SettingsRootSwitch.Room(model:model)}"
            )
        )
        // Drawn at the rows' own trailing gutter, or it misses the room.
        #expect(
            try squashed("SettingsShellHeader.swift").contains(
                "SettingsRootSwitch(model:model)"
                    + ".padding(.top,SettingsHeaderBar.topInset)"
                    + ".padding(.trailing,SettingsHeaderBar.gutter)"
            )
        )
    }

    /// The header's ground runs the window's width under the sidebar.
    @Test("the sidebar brings the page's ground over the header's")
    func sidebarCoversTheHeaderGround() throws {
        #expect(
            try squashed("SettingsView.swift").contains(
                ".background{SettingsTheme.page.padding(.leading,"
                    + "-SettingsShellWidth.sidebarInset)}.zIndex(1)"
                    + ".transition(ShellSidebarTransition(span:span))"
            )
        )
    }

    /// The shell insets Advanced by the span the column is measured
    /// from, once for its title and once for its page.
    @Test("the span has one source")
    func spanHasOneSource() throws {
        let shell = SettingsShellWidth.self
        #expect(shell.span(rail: true) == shell.railSpan)
        #expect(shell.span(rail: false) == shell.sidebarSpan)
        let view = try squashed("SettingsView.swift")
        #expect(view.contains("letspan=SettingsShellWidth.span(rail:rail)"))
        #expect(view.occurrences(of: ".padding(.leading,span)") == 2)
        #expect(
            view.contains("chrome(inset:model.showsSimple?0:span)")
        )
    }
}
