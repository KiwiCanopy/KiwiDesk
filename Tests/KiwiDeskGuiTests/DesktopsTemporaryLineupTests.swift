import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// A temporary lineup on the overview's strip (#4234): its words and
/// ⌘S, which adds it to the profile.
@Suite("Desktop overview temporary lineup (#4234)")
@MainActor
struct DesktopsTemporaryLineupTests {
    private let keys = DesktopsLineupKeysTests()

    private static let withTemp =
        DesktopsLineupStripTests.lineups() + [
            DesktopOverview.Lineup(
                name: "Temp",
                spaces: ["7", "8"],
                isTemporary: true
            )
        ]

    @Test("⌘S adds the selected temporary lineup alone (#4234)")
    func addsToTheProfile() {
        LocalizationManager.shared.select("en")
        let box = DesktopsLineupKeysTests.Box()
        let model = keys.model(box, lineups: Self.withTemp)
        let panel = keys.panel(model)
        // Off the strip, and on a lineup of the profile, nothing.
        #expect(keys.press(panel, model, 1, "s", .command) == .keep)
        _ = keys.press(panel, model, 124, "\u{F703}", .command)
        _ = keys.press(panel, model, 1, "s", .command)
        #expect(box.actions.isEmpty)
        model.desktops?.state.select(lineup: "Temp")
        _ = keys.press(panel, model, 1, "s", .command)
        #expect(box.actions == [.addLineup("Temp")])
        #expect(JumpKey.keep.keepsOpen)
    }

    @Test("⌘S adds under the opener's own modifiers")
    func addsUnderTheOpener() {
        let box = DesktopsLineupKeysTests.Box()
        let model = keys.model(box, lineups: Self.withTemp)
        let panel = keys.panel(model)
        model.latchOpener([.control, .option])
        model.desktops?.state.select(lineup: "Temp")
        let held: NSEvent.ModifierFlags = [.control, .option, .command]
        _ = keys.press(panel, model, 124, "\u{F703}", held)
        model.desktops?.state.select(lineup: "Temp")
        _ = keys.press(panel, model, 1, "s", held)
        #expect(box.actions == [.addLineup("Temp")])
        #expect(!JumpKey.keep.readsHeldCommand(on: .windows))
    }

    @Test("a refused add says why, and re-reads the strip")
    func refusals() {
        LocalizationManager.shared.select("en")
        #expect(DesktopsAction.addLineup("Temp").namesLineup)
        #expect(DesktopsAction.showLineup("Temp").namesLineup)
        #expect(!DesktopsAction.jumpWindow(WindowID(1)).namesLineup)
        #expect(
            DesktopsText.addRefusal(.notATemporaryLineup)
                == "This lineup was deleted"
        )
        #expect(
            DesktopsText.addRefusal(.held)
                == "Held Spaces can’t be added to the profile"
        )
        #expect(
            DesktopsText.addRefusal(.declaredElsewhere("init.lua"))
                == "init.lua sets this lineup’s Spaces"
        )
        #expect(
            DesktopsText.addRefusal(.otherCount)
                == "For a different number of screens"
        )
        #expect(
            DesktopsText.addRefusal(.movedSpaces)
                == "The profile keeps these Spaces on other screens"
        )
    }

    @Test("a temporary lineup says so and its line names ⌘S (#4234)")
    func temporaryLineup() throws {
        LocalizationManager.shared.select("en")
        var state = DesktopsStateTests.state(
            DesktopsLineupStripTests.overview(Self.withTemp)
        )
        state.select(lineup: "Mail")
        #expect(!keys.footer(state).hints.contains("⌘S Add to profile"))
        state.select(lineup: "Temp")
        let line = keys.footer(state)
        #expect(
            Array(line.hints.prefix(3)) == [
                "↩ Show lineup", "⌘S Add to profile",
                "⌘1–4 Show directly",
            ]
        )
        #expect(keys.footer(state, .command).lit.contains(1))
        #expect(
            DesktopsText.spoken(state)
                == "Lineups: Temp, temporary, Spaces: 7 and 8"
        )
    }

    @Test("an add keeps KiwiHub open on the lineup's new name (#4234)")
    func reloadSelectsTheNewName() {
        let model = keys.model(lineups: Self.withTemp)
        let place = model.desktops?.state.place
        model.desktops?.state.select(lineup: "Temp")
        model.desktopsDoors.load = {
            DesktopsLineupStripTests.overview(
                DesktopsLineupStripTests.lineups() + [
                    DesktopOverview.Lineup(
                        name: "1",
                        spaces: ["7", "8"]
                    )
                ]
            )
        }
        model.reloadDesktops(selecting: "1")
        #expect(model.desktops?.state.strip?.lineup == "1")
        model.handle(.escape, repeated: false)
        #expect(model.desktops?.state.place == place)
    }

    @Test("the controller runs the add and the strip draws the mark")
    func wiring() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Jump")
        func squash(_ file: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            ).split(whereSeparator: \.isWhitespace).joined()
        }
        let desktops = try squash("JumpPanelController+Desktops.swift")
        #expect(
            desktops.contains(
                "ifcase.addLineup(letname)=action{"
                    + "switchcore.addLineupToProfile(name){"
            )
        )
        #expect(desktops.contains("model.reloadDesktops(selecting:kept)"))
        #expect(
            desktops.contains(
                "case.addLineup(letname):"
                    + "returncore.lineupScopeRefusal(of:name)"
            )
        )
        #expect(
            try squash("LineupStripView.swift").contains(
                "isTemporary:lineup.isTemporary"
            )
        )
    }
}
