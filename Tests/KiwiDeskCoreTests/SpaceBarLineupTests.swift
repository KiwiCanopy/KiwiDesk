import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// What the Space Bar's lineup cell shows and lists (#4230), read
/// from the live lineups while the bar is built.
@Suite("Space Bar lineup cell content (#4230)", .serialized)
@MainActor
struct SpaceBarLineupTests {
    private let look = SpaceBarLook()

    @Test("the current lineup, by its name cut as a Space's is")
    func namesTheCurrent() throws {
        LocalizationManager.shared.select("en")
        let desk = try LineupDesk.make()
        desk.show("Mail")
        let cell = try #require(desk.core.spaceBarLineup(style: look))
        #expect(cell.name == "Mail")
        #expect(cell.glyph == .text("MA", tinted: true))
        #expect(!cell.temporary)
    }

    @Test(
        "digits keep three, an icon wins",
        arguments: [
            ("1", nil, SpaceGlyph.text("1", tinted: true)),
            ("0012", nil, .text("001", tinted: true)),
            ("T12", nil, .text("T12", tinted: true)),
            ("Tab", nil, .text("TA", tinted: true)),
            ("1", "star", .symbol("star")),
        ]
    )
    func ladder(name: String, icon: String?, glyph: SpaceGlyph) {
        LocalizationManager.shared.select("en")
        #expect(KiwiCore.identifierGlyph(name: name, icon: icon) == glyph)
    }

    @Test("the quiet cell stays while no lineup shows")
    func noneShowing() throws {
        LocalizationManager.shared.select("en")
        let desk = try LineupDesk.make()
        desk.show("Mail")
        desk.go("5")
        #expect(desk.core.spaceBarLineup(style: look) == SpaceBarLineup.none)
    }

    @Test("no lineup to show, or the switch off, draws no cell")
    func noCell() throws {
        LocalizationManager.shared.select("en")
        let desk = try LineupDesk.make()
        var off = look
        off.showLineup = false
        #expect(desk.core.spaceBarLineup(style: off) == nil)
        desk.core.execute("delete_lineup", args: [.string("Mail")])
        #expect(desk.core.spaceBarLineup(style: look) != nil)
        desk.core.execute("delete_lineup", args: [.string("Project")])
        #expect(desk.core.spaceBarLineup(style: look) == nil)
        // One for another screen count offers nothing here.
        let far = desk.core.execute(
            "define_lineup",
            args: [.string("Far"), .object(["3/1": .string("1")])]
        )
        #expect(far.isSuccess)
        #expect(desk.core.spaceBarLineup(style: look) == nil)
    }

    @Test("the list checks the current and greys one with no Space")
    func listRows() throws {
        LocalizationManager.shared.select("en")
        let desk = try LineupDesk.make()
        desk.define("Lost", ["99", nil])
        desk.show("Mail")
        let far = desk.core.execute(
            "define_lineup",
            args: [.string("Far"), .object(["3/1": .string("1")])]
        )
        #expect(far.isSuccess)
        let rows = desk.core.barMenuRows(.lineupList)
        #expect(rows.map(\.title) == ["Project", "Mail", "Lost"])
        #expect(rows.map(\.checked) == [false, true, false])
        #expect(rows.map(\.enabled) == [true, true, false])
        #expect(rows.map { $0.subtitle != nil } == [false, false, true])
    }

    @Test("a row shows its lineup")
    func rowShows() throws {
        LocalizationManager.shared.select("en")
        let desk = try LineupDesk.make()
        desk.show("Mail")
        let row = try #require(desk.core.barMenuRows(.lineupList).first)
        guard case .action(let perform) = row.kind else {
            Issue.record("not an action")
            return
        }
        perform()
        #expect(desk.shown == ["1", "2"])
    }

    @Test("a right-click offers New Lineup above the shelf's rows")
    func rightClick() throws {
        LocalizationManager.shared.select("en")
        let desk = try LineupDesk.make()
        let rows = desk.core.barMenuRows(.lineup)
        #expect(rows.first?.title == desk.core.newLineupRow().title)
        #expect(
            rows.suffix(3).map(\.title)
                == desk.core.shelfSectionRows().map(\.title)
        )
    }

    @Test("a temporary lineup wears the hourglass")
    func temporary() throws {
        LocalizationManager.shared.select("en")
        let core = try HeldSpaceDesk().docked()
        #expect(core.execute("new_lineup").isSuccess)
        let cell = try #require(core.spaceBarLineup(style: look))
        #expect(cell.temporary)
        #expect(cell.glyph == .symbol("hourglass"))
        #expect(
            SpaceBarLineupView.spoken(cell)
                != SpaceBarLineupView.hoverName(cell.name)
        )
    }

    @Test("a temporary lineup for other screens draws no cell")
    func temporaryElsewhere() throws {
        LocalizationManager.shared.select("en")
        let desk = try LineupDesk.make()
        for name in ["Project", "Mail"] {
            desk.core.execute("delete_lineup", args: [.string(name)])
        }
        let slot = try #require(ScreenSlotKey(count: 3, number: 1))
        let temp = try #require(
            Lineup(name: "Temp", count: 3, cells: [slot: "1"])
        )
        desk.core.lineups.rewriteTemporary { $0 = [temp] }
        #expect(desk.core.lineupReadings.map(\.temporary) == [true])
        #expect(desk.core.lineupListRows().isEmpty)
        #expect(desk.core.spaceBarLineup(style: look) == nil)
    }

    /// A retile held through a switch drew the old cells.
    @Test("a temporary lineup that followed its Spaces repaints once")
    func followedRepaints() throws {
        LocalizationManager.shared.select("en")
        let desk = try LineupDesk.make()
        let shown = desk.shown
        try #require(shown.count == 2)
        let first = try #require(desk.core.liveSlot(of: SpaceID(shown[0])))
        let second = try #require(desk.core.liveSlot(of: SpaceID(shown[1])))
        let temp = try #require(
            Lineup(
                name: "Temp",
                count: first.count,
                cells: [
                    first: SpaceID(shown[1]), second: SpaceID(shown[0]),
                ]
            )
        )
        desk.core.lineups.rewriteTemporary { $0 = [temp] }
        let meter = WorkMeter()
        desk.core.tiler.meter = meter
        desk.core.settleLineup()
        #expect(meter.snapshot(reset: false).counts.barRenders == 1)
        desk.core.settleLineup()
        #expect(meter.snapshot(reset: false).counts.barRenders == 1)
    }

    @Test("VoiceOver never hears the bare name")
    func spoken() {
        LocalizationManager.shared.select("en")
        let one = SpaceBarLineup(name: "1", glyph: .text("1", tinted: true))
        #expect(SpaceBarLineupView.hoverName(one.name) == "1")
        #expect(SpaceBarLineupView.spoken(one) == "Lineup 1")
        #expect(SpaceBarLineupView.spoken(.none) == "No lineup showing")
    }

    @Test("the hover's one line is the full name")
    func peekContent() {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        let peek = core.barPeekContent(.lineup("Long name"), on: nil)
        #expect(peek?.empty?.title == "Long name")
        #expect(peek?.empty?.rows.isEmpty == true)
        #expect(peek?.hasNothingToShow == false)
        // The cell speaks; a bare "1" beside it would not (#4230).
        #expect(peek?.speaks == false)
        #expect(BarPeekContent(empty: core.pocketEmptyState()).speaks)
        let none = core.barPeekContent(.lineup(nil), on: nil)
        #expect(none?.empty?.title == "No lineup showing")
        #expect(!BarPeekSource.lineup("1").isList)
        #expect(!BarPeekSource.lineup("1").opensOnClick)
    }
}
