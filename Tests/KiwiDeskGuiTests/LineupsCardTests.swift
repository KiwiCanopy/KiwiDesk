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
        let sentences = LineupsGates.InertReason.allCases.map {
            LineupsGateHelp.sentence(for: $0)
        }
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

    private func summary(_ name: String, _ counts: Set<Int>)
        -> ProfileSummary
    {
        ProfileSummary(
            name: name,
            profileID: .legacy(name: name),
            counts: counts,
            sets: [],
            defaultCounts: [],
            matchesLive: false,
            matchesConnectedCount: false,
            spaceCount: 0,
            shortcutOverrideCount: 0,
            isBuiltIn: false
        )
    }

    @Test("a count the listed profile has no setup for is marked")
    func unknownCountMarked() {
        let model = Fix.model()
        let unknown = L(
            "lineups.group.unknown_count",
            "This profile has no screen setup with this many screens "
                + "yet."
        )
        // No saved profile: nothing to judge by, so no mark.
        #expect(model.lineupPlaces.knownCounts == nil)
        #expect(
            model.lineupPlaces.reading(Fix.lineup("Nine", count: 9))
                .knownCount
        )
        let notConnected = L(
            "lineups.group.not_connected",
            "Used only with this many screens connected."
        )
        #expect(
            LineupsCard.groupNote(9, in: model.lineupPlaces) == notConnected
        )
        #expect(LineupsCard.groupNote(1, in: model.lineupPlaces) == nil)
        model.profiles.summaries = [
            summary("Desk", [1, 2]), summary("Two", [2]),
        ]
        model.activeProfile = "Desk"
        let places = model.lineupPlaces
        #expect(!places.reading(Fix.lineup("Nine", count: 9)).knownCount)
        #expect(places.reading(Fix.lineup("Two", count: 2)).knownCount)
        #expect(LineupsCard.groupNote(9, in: places) == unknown)
        #expect(LineupsCard.groupNote(2, in: places) != unknown)
        #expect(LineupsCard.groupNote(1, in: places) == nil)
        // A stored profile's draft is judged by that profile, even at
        // the connected count.
        model.target = .storedProfile("Two")
        #expect(model.lineupProfileCounts == [2])
        #expect(LineupsCard.groupNote(1, in: model.lineupPlaces) == unknown)
        // Under Lua the card lists the live lineups: the live profile.
        model.guiManaged = false
        #expect(model.lineupProfileCounts == [1, 2])
    }

    @Test("under Lua the card leaves a temporary lineup out (#4234)")
    func luaCardSkipsTemporary() {
        let model = Fix.model()
        model.guiManaged = false
        model.core.lineups.define(Fix.lineup("Lua", [Fix.left: "1"]))
        model.core.lineups.addTemporary(
            Fix.lineup("Temp", [Fix.left: "2"])
        )
        #expect(model.listedLineups.map(\.name) == ["Lua"])
        #expect(model.shortcutLineups.map(\.name) == ["Lua"])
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
                "Components/Lineups/LineupsCard.swift",
                "ifletnote=Self.groupNote(count,in:places){Text(note)"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                "groupHeader(group.count,in:places)"
            ),
            // A deletion lands on the next row's name field, or on
            // Add Lineup (#816).
            (
                "Components/Lineups/LineupRow.swift",
                ".focused($returning,equals:.row(lineup.name))"
            ),
            (
                "Components/Lineups/LineupsCard+Add.swift",
                ".disabled(reason!=nil).focused($returning,equals:.add)"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                "returning=neighbour.map(Landing.row)??.add"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                "screenCount:places.count"
            ),
            // A drag draws and writes one screen count's rows.
            (
                "Components/Lineups/LineupsCard.swift",
                "ForEach(displayed(group.lineups),id:"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                "ifnow!=.key{reorder.abandon("
            ),
            (
                "Components/Lineups/LineupRow.swift",
                "order:{model.lineupPeers(of:lineup.name)},"
                    + "write:model.reorderLineups,"
                    + "movable:canMove(-1)||canMove(1)"
            ),
            // A new lineup is shown with the cursor in its name.
            (
                "Components/Lineups/LineupsCard+Add.swift",
                "revealed=model.addLineup(start)"
            ),
            (
                "Components/Lineups/LineupsCard.swift",
                "proxy.scrollTo(anchor,anchor:.center)"
                    + "returning=.row(name)"
            ),
            (
                "Components/Lineups/LineupRow.swift",
                ".rowAnchored(Self.anchor(lineup.name))"
            ),
            // The diff list, the Save and the Inactive group read the
            // lineups' one owner each.
            ("SettingsDiffRowSource.swift", "old:model.diffBaseline"),
            (
                "SettingsDiffRowSource.swift",
                "lineupRenames:model.lineupRenames"
            ),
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
