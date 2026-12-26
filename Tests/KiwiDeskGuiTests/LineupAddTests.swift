import Combine
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Add Lineup's second choice and the order a drag writes (#4152 ▸
/// lane 8).
@MainActor
@Suite("Adding and ordering lineups (#4152)", .serialized)
struct LineupAddTests {
    private typealias Fix = LineupFixture

    @Test("With New Spaces adds one pinned Space per area, last")
    func newSpaces() throws {
        let model = Fix.model([Fix.lineup("1")])
        let name = model.addLineup(.newSpaces)
        #expect(name == "2")
        let added = try #require(model.config.lineups.last)
        let left = try #require(added.cells[Fix.left])
        let right = try #require(added.cells[Fix.right])
        #expect(added.cells.count == 2)
        #expect(model.config.spaces == ["1", "2", "3", left, right])
        #expect(model.config.spacePins[left] == Fix.left)
        #expect(model.config.spacePins[right] == Fix.right)
        // The page reads them where the lineup puts them.
        let places = model.lineupPlaces
        #expect(places.slotOf[left] == Fix.left)
        #expect(places.slotOf[right] == Fix.right)
    }

    @Test("the lineup and its Spaces are one change to the draft")
    func oneChange() {
        let model = Fix.model()
        let made = model.lineupAddition(.newSpaces)
        var writes = 0
        let watch = model.$config.dropFirst().sink { _ in writes += 1 }
        model.addLineup(.newSpaces)
        watch.cancel()
        #expect(writes == 1)
        #expect(made?.lineup == model.config.lineups.last)
        #expect(made?.spaces == Array(model.config.spaces.suffix(2)))
    }

    /// The Space a draft deletes is live until the Save, with its
    /// shortcuts and rules.
    @Test("new numbers skip a Space this draft deleted")
    func skipsTheDeleted() {
        let model = Fix.model()
        model.config.spaces = ["1", "2"]
        #expect(model.nextSpaceNumber != "3")
        let made = model.lineupAddition(.newSpaces)
        #expect(made?.spaces.contains("3") == false)
        // Typed by hand, the name is free again.
        #expect(!model.takenSpaceNames.contains("3"))
    }

    /// A stored profile is another arrangement: live Spaces it lacks
    /// take no number there.
    @Test("a stored profile's draft counts its own Spaces")
    func storedDraftIsItsOwn() {
        let model = Fix.model()
        model.core.state.workspaces.ensureSpace("4")
        #expect(model.nextSpaceNumber != "4")
        model.target = .storedProfile("Two")
        #expect(model.nextSpaceNumber == "4")
        model.core.initDeclaredSpaces = ["4"]
        #expect(model.nextSpaceNumber == "5")
    }

    /// A Save there stores no pin, and a cell off the main area is
    /// dead without one.
    @Test("another profile's screens offer no new Spaces")
    func ownedElsewhere() throws {
        let model = Fix.model()
        let core = model.core
        let set = [MonitorSet(monitors: core.liveFingerprints)]
        let write = { (name: String, sets: [MonitorSet]) in
            _ = try core.profiles.write(
                Profile(
                    name: name,
                    monitorSets: sets,
                    spaces: ["1"],
                    spaceModes: [:],
                    settings: TilingSettings()
                )
            )
        }
        try write("Desk", set)
        try core.loadProfile(named: "Desk")
        try #require(core.profiles.currentName == "Desk")
        #expect(model.lineupAddition(.newSpaces) != nil)
        // A load takes the screens, so they are moved away after it.
        try write("Desk", [MonitorSet(monitors: ["A:100x100"])])
        try write("Other", set)
        #expect(model.newSpacesLosePins)
        #expect(model.lineupAddition(.newSpaces) == nil)
        #expect(model.lineupAddition(.currentSpaces) != nil)
    }

    @Test("the lineup's revert leaves its Spaces")
    func revertKeepsTheSpaces() {
        let model = Fix.model()
        guard let name = model.addLineup(.newSpaces) else {
            Issue.record("nothing added")
            return
        }
        model.revertLineup(name)
        #expect(model.config.lineups.isEmpty)
        #expect(model.config.spaces.count == 5)
    }

    @Test("each choice names the Spaces it takes")
    func details() {
        LocalizationManager.shared.select("en")
        #expect(
            LineupsCard.detail(.currentSpaces, ["1", "3"])
                == "Spaces shown now: 1 and 3"
        )
        #expect(
            LineupsCard.detail(.newSpaces, ["4", "5"])
                == "Adds Spaces: 4 and 5"
        )
        #expect(
            Set(LineupStart.allCases.map(LineupsCard.title)).count == 2
        )
    }

    // MARK: - Order

    @Test("a drag's order moves one screen count's lineups alone")
    func reorderKeepsTheOthers() {
        let model = Fix.model([
            Fix.lineup("A"), Fix.lineup("Two", count: 2), Fix.lineup("B"),
            Fix.lineup("C"),
        ])
        #expect(model.lineupPeers(of: "B") == ["A", "B", "C"])
        model.reorderLineups(["C", "A", "B"])
        #expect(
            model.config.lineups.map(\.name) == ["C", "Two", "A", "B"]
        )
    }

    @Test(
        "an order that is not the whole group writes nothing",
        arguments: [
            ["B", "A", "Two"], ["B"], [], ["B", "A", "Gone"],
            ["A", "A"], ["A", "B"],
        ]
    )
    func refusesAnotherOrder(_ names: [String]) {
        let model = Fix.model([
            Fix.lineup("A"), Fix.lineup("Two", count: 2), Fix.lineup("B"),
        ])
        var writes = 0
        let watch = model.$config.dropFirst().sink { _ in writes += 1 }
        model.reorderLineups(names)
        watch.cancel()
        #expect(writes == 0)
    }
}
