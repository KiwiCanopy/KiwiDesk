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
                "Sources/KiwiDesk/Settings/Components/Lineups"
            )
        let needles = [
            ("LineupsCard.swift", "gates.inertReason(for:.spaces(.lineups))"),
            ("LineupRow.swift", "gates.editsCells("),
            // A deletion lands on the next row's name field, or on
            // Add Lineup (#816).
            (
                "LineupRow.swift",
                ".focused($returning,equals:.row(lineup.name))"
            ),
            ("LineupsCard.swift", ".focused($returning,equals:.add)"),
            (
                "LineupsCard.swift",
                "returning=neighbour.map(Landing.row)??.add"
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
