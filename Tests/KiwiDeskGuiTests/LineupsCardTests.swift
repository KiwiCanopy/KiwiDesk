import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What the Lineups card draws and greys (#3821 rulings 3, 8, 15).
@MainActor
@Suite("Lineups card (#3821)", .serialized)
struct LineupsCardTests {
    private typealias Fix = LineupFixture

    private func gates(
        guiManaged: Bool = true,
        placementEditable: Bool = true,
        areas: Int = 2,
        screens: Int = 1
    ) -> LineupsGates {
        LineupsGates(
            guiManaged: guiManaged,
            placementEditable: placementEditable,
            areaCount: areas,
            screenCount: screens
        )
    }

    @Test("Add Lineup greys for each declared cause")
    func addGreys() {
        let key = SettingKey.spaces(.lineups)
        #expect(gates().inertReason(for: key) == nil)
        #expect(gates(guiManaged: false).inertReason(for: key) == .luaOwned)
        #expect(
            gates(placementEditable: false).inertReason(for: key)
                == .noLayoutHere
        )
        #expect(gates(areas: 1).inertReason(for: key) == .oneArea)
        // Two screens of one model and size read as one area.
        #expect(
            gates(areas: 1, screens: 2).inertReason(for: key)
                == .sameScreens
        )
        #expect(gates(areas: 2, screens: 2).inertReason(for: key) == nil)
        #expect(LineupsGates.resolved == SpacesGates.resolvedElsewhere)
        let sentences = LineupsGates.InertReason.allCases.map(
            LineupsGateHelp.sentence
        )
        #expect(
            Set(sentences).count == LineupsGates.InertReason.allCases.count
        )
    }

    @Test("cells are picked at the connected count alone")
    func cellsEditAtTheConnectedCount() {
        #expect(gates().editsCells(count: 2, connected: 2))
        #expect(!gates().editsCells(count: 1, connected: 2))
        #expect(!gates(guiManaged: false).editsCells(count: 2, connected: 2))
        #expect(
            !gates(placementEditable: false)
                .editsCells(count: 2, connected: 2)
        )
        // One area greys Add only: a list saved elsewhere stays
        // the user's.
        #expect(gates(areas: 1).editsList)
        #expect(!gates(guiManaged: false).editsList)
    }

    @Test("the connected count leads, then rising, in list order")
    func groupsByCount() {
        let groups = LineupsCard.groups(
            [
                Fix.lineup("Three", count: 3), Fix.lineup("A", count: 2),
                Fix.lineup("One"), Fix.lineup("B", count: 2),
            ],
            connected: 2
        )
        #expect(groups.map(\.count) == [2, 1, 3])
        #expect(groups[0].lineups.map(\.name) == ["A", "B"])
    }

    @Test("a cell says where its Space is now")
    func cellStates() {
        let model = Fix.model()
        let gone = ScreenSlotKey(count: 1, number: 1, areaID: 7)!
        let drawn = LineupCell.drawn(
            for: Fix.lineup("Work", [Fix.left: "3", gone: "9"]),
            in: model.lineupPlaces
        )
        #expect(
            drawn == [
                LineupCell(
                    slot: Fix.left,
                    space: "3",
                    state: .moved(to: Fix.right)
                ),
                LineupCell(slot: Fix.right, space: nil, state: .empty),
                LineupCell(slot: gone, space: "9", state: .gone),
            ]
        )
        let live = LineupCell.drawn(
            for: Fix.lineup("Work", [Fix.left: "1"]),
            in: model.lineupPlaces
        )
        #expect(live.map(\.state) == [.live, .empty])
    }

    /// No area of another count is known here, so its cells claim
    /// nothing about where a Space is.
    @Test("another count's lineup draws its own cells only")
    func otherCountDrawsItsCells() {
        let slot = ScreenSlotKey(count: 2, number: 2)!
        let drawn = LineupCell.drawn(
            for: Fix.lineup("Two", [slot: "9"], count: 2),
            in: Fix.model().lineupPlaces
        )
        #expect(drawn == [LineupCell(slot: slot, space: "9", state: .live)])
    }

    @Test("a count the profile has no screen setup for is marked")
    func unknownCountMarked() {
        let model = Fix.model()
        let nine = Fix.lineup("Nine", count: 9)
        let two = Fix.lineup("Two", count: 2)
        // No saved profile live: only the connected count is known.
        #expect(!model.lineupPlaces.reading(two).knownCount)
        #expect(model.lineupPlaces.reading(Fix.lineup("One")).knownCount)
        model.profileSummaries = [
            ProfileSummary(
                name: "Desk",
                profileID: .legacy(name: "Desk"),
                counts: [1, 2],
                sets: [],
                defaultCounts: [],
                matchesLive: true,
                matchesConnectedCount: true,
                spaceCount: 0,
                shortcutOverrideCount: 0,
                isBuiltIn: false
            )
        ]
        model.activeProfile = "Desk"
        #expect(model.lineupPlaces.reading(two).knownCount)
        #expect(!model.lineupPlaces.reading(nine).knownCount)
        #expect(
            LineupWords.unknownCount(9)
                == "No screen setup yet with this many screens: 9"
        )
    }

    @Test("the card's two pointers place their link")
    func pointersPlaceTheirLink() {
        for prose in [
            LineupsCard.shortcutsProse,
            LineupsGateHelp.sentence(for: .oneArea),
        ] {
            #expect(prose.contains(CrossReferenceRow.linkSlot))
        }
    }

    /// Each view asks the resolver, never a copy of its predicate,
    /// and a deletion states where the focus goes.
    @Test("the card and its rows are wired to the gates and focus")
    func viewsAreWired() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings"
            )
        let needles = [
            (
                "Components/Lineups/LineupsCard.swift",
                "gates.inertReason(for:.spaces(.lineups))"
            ),
            ("Components/Lineups/LineupRow.swift", "gates.editsCells("),
            (
                "Components/Lineups/LineupRow.swift",
                "if!places.reading(lineup).knownCount{"
                    + "Text(LineupWords.unknownCount(lineup.count))"
            ),
            // A deletion lands on the next row's name field, or on
            // Add Lineup (#816).
            (
                "Components/Lineups/LineupRow.swift",
                ".focused($returning,equals:.row(lineup.name))"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                ".focused($returning,equals:.add)"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                "returning=neighbour.map(Landing.row)??.add"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                "screenCount:places.count"
            ),
            // The diff list, the Save and the Inactive group read the
            // lineups' one owner each.
            ("SettingsDetailPanel.swift", "old:model.diffBaseline"),
            ("SettingsDetailPanel.swift", "lineupRenames:model.lineupRenames"),
            (
                "SettingsModel+Profiles.swift",
                "committing.lineups=committedLineups"
            ),
            (
                "Sections/ShortcutsSection.swift",
                "lineups:model.shortcutLineups.map(\\.name)"
            ),
        ]
        for (file, needle) in needles {
            let source = SourceScan.stripComments(
                try String(
                    contentsOf: root.appendingPathComponent(file),
                    encoding: .utf8
                )
            )
            .split(whereSeparator: \.isWhitespace).joined()
            #expect(source.contains(needle), "\(file)")
        }
    }
}
